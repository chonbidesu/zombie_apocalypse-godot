extends RefCounted
## Block work on the simulation owner. Each pool lasts one dispatch and contains
## references to real residents. No pooled AP, damage, inventory or new actors.

const C = preload("res://scripts/catalog.gd")
const AI = preload("res://scripts/npc_ai.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Planner = preload("res://scripts/npc_utility/planner.gd")
const CONTACT_STEPS := C.CLOCK_STEPS_PER_MINUTE
const WORK_STEPS := 3 * CONTACT_STEPS

var interval_minutes: int = clampi(int(ProjectSettings.get_setting(
	"simulation/levels/neighbourhood_interval_minutes", 15)), 10, 30):
	set(value):
		interval_minutes = clampi(value, 10, 30)
		_pending.clear()
var resolving := false
var _pending: Dictionary[int, int] = {}
# Diagnostic counts only. Neither influences scheduling or save continuation.
var rounds := 0
var actions := 0


func save_work() -> Array:
	var result := []
	var sites := _pending.keys()
	sites.sort()
	for site in sites: result.append([site, _pending[site]])
	return result


static func valid_work(work: Variant, size: int, step: int) -> bool:
	if not work is Array or work.size() > size: return false
	var previous := -1
	for entry in work:
		if not entry is Array or entry.size() != 2: return false
		for n in entry:
			if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or n != int(n): return false
		if entry[0] <= previous or entry[0] >= size: return false
		if entry[1] <= step or entry[1] > step + WORK_STEPS or int(entry[1]) % CONTACT_STEPS != 0: return false
		previous = int(entry[0])
	return true


func reset(levels: Levels, work: Array = []) -> void:
	_pending.clear()
	rounds = 0
	actions = 0
	if levels == null: return
	for entry in work:
		if levels.level_at(int(entry[0])) == Levels.Level.NEIGHBOURHOOD:
			_pending[int(entry[0])] = int(entry[1])


func cancel(site: int) -> void:
	_pending.erase(site)


# Targets include people who are asleep or too busy to help. Workers are a
# subset and can fill several roles, but can commit only once per round.
class Pool:
	var people: Array[Dictionary] = []
	var humans: Array[Dictionary] = []
	var undead: Array[Dictionary] = []
	var threats: Array[Dictionary] = []
	var available: Array[Dictionary] = []
	var technicians: Array[Dictionary] = []
	var medics: Array[Dictionary] = []
	var builders: Dictionary[int, bool] = {}
	var mechanics: Dictionary[int, bool] = {}
	var attackers: Array[int] = []

	func include(s, a: Dictionary) -> void:
		people.append(a)
		if a.human:
			if not a.down: humans.append(a)
		else:
			undead.append(a)
			if not a.down and not a.wants_revive: threats.append(a)
		if a.dormant or s._npc_due(a) > s.clock_step or a.busy_until > s.now(): return
		if s.npc_is_offline(a):
			if a.get("recovery_mode", "") == "": s._begin_npc_recovery(a)
			return
		if a.get("recovery_mode", "") != "": a.recovery_mode = ""
		available.append(a)
		if a.down: return
		if not a.human:
			if not a.wants_revive and a.ap >= s.cost(a, "break"): attackers.append(a.id)
			return
		var construction: bool = s.has_skill(a, "construction")
		if construction or (s.current_block(a).barricade == 0 and not s.item_kind(a, "length_of_pipe").is_empty()):
			builders[a.id] = true
		if construction and not s.item_kind(a, "toolbox").is_empty(): mechanics[a.id] = true
		if not s.item_kind(a, "first_aid_kit").is_empty():
			if s.has_skill(a, "first_aid"): medics.push_front(a)
			else: medics.append(a)
		if (s.has_skill(a, "lab_experience") and not s.item_kind(a, "syringe").is_empty()
				or s.has_skill(a, "necro_employment") and not s.item_kind(a, "dna_extractor").is_empty()):
			technicians.append(a)

	# One shared focus per compartment. Pop neutralised opponents as the
	# fight progresses. The reverse ID tie-break leaves the lowest ID last.
	func focus(s, a: Dictionary) -> Dictionary:
		while not threats.is_empty():
			var target := threats.back() as Dictionary
			if not target.down and not target.human and s.nearby(a, target): return target
			threats.pop_back()
		return {}

	func rank_threats(s) -> void:
		if threats.size() < 2 or humans.is_empty(): return
		threats.sort_custom(func(left, right):
			var x := Planner._tagged_threat(s, left)
			var y := Planner._tagged_threat(s, right)
			return x < y if x != y else left.id > right.id)


func tick(s) -> void:
	if s.clock_step % CONTACT_STEPS != 0: return
	var sites: Array[int] = []
	if s.minute % interval_minutes == 0:
		_pending.clear()
		sites = s.simulation_levels.occupied_neighbourhood(s.spatial)
	elif not _pending.is_empty():
		for site in _pending:
			if _pending[site] == s.clock_step: sites.append(site)
		sites.sort()
	else:
		return
	for site in sites:
		_pending.erase(site)
		if s.simulation_levels.level_at(site) != Levels.Level.NEIGHBOURHOOD: continue
		s.advance_inactive_block(site, s.clock_step)
		var inside := Pool.new()
		var outside := Pool.new()
		for id: int in s.spatial.get(site, []):
			var a: Dictionary = s.actors[id]
			if id != 0: (inside if a.inside else outside).include(s, a)
		if inside.available.is_empty() and outside.available.is_empty(): continue
		# The resolver owns every roll. Scope its stream to this site and step.
		var detailed_rng: RandomNumberGenerator = s.rng
		s.rng = s.abstract_rng(site, s.clock_step, "neighbourhood")
		var before: int = s.metrics.npc_actions
		resolving = true
		_resolve(s, s.blocks[site], inside, outside)
		resolving = false
		s.rng = detailed_rng
		rounds += 1
		actions += s.metrics.npc_actions - before
		if s.simulation_levels.level_at(site) != Levels.Level.NEIGHBOURHOOD: continue
		# Only productive sites continue. A walk alone cannot schedule another
		# block. All follow-ups end at the next neighbourhood assessment.
		var delay := mini(_continuation(s, inside), _continuation(s, outside))
		if _under_pressure(inside, outside) and delay == WORK_STEPS:
			delay = CONTACT_STEPS
		if delay <= WORK_STEPS and s.minute % interval_minutes + delay / CONTACT_STEPS < interval_minutes:
			_pending[site] = s.clock_step + delay


func _continuation(s, pool: Pool) -> int:
	var delay := WORK_STEPS + 1
	var fighting := false
	var defending := false
	for a in pool.available:
		if a.busy_until <= s.now() or a.last_action == "move": continue
		if a.last_action in ["attack", "bite"]:
			if a.human: defending = true
			else: fighting = true
		delay = WORK_STEPS
	# Mutual attacks wake each side on cooldown. An offline victim or a
	# defender who stops to reload does not wake the attackers.
	if fighting and defending: return CONTACT_STEPS
	return delay


func _under_pressure(inside: Pool, outside: Pool) -> bool:
	return outside.humans.is_empty() and outside.attackers.size() >= 3 and not inside.builders.is_empty()


func _resolve(s, b: Dictionary, inside: Pool, outside: Pool) -> void:
	# A successful transaction sets busy_until, including training and equips.
	# A death, injection or a newly activated trail may cancel later work.
	for pool in [inside, outside]:
		if pool.available.is_empty(): continue
		for a in pool.available:
			if a.down and s.minute >= a.ready_at:
				if not s.npc_planner.train_before_standing(s, a): s._try(a, "stand")
		if not _treat(s, b, pool): return
		pool.rank_threats(s)
		# Rotate initiative rather than always resolving the lower survivor IDs first.
		var first: int = s.rng.randi_range(0, pool.available.size() - 1)
		for offset in pool.available.size():
			var a: Dictionary = pool.available[(first + offset) % pool.available.size()]
			if a.down or a.busy_until > s.now(): continue
			if a.human:
				_survivor(s, a, b, pool, outside)
			elif a.wants_revive:
				_seek_treatment(s, a, b)
			else:
				# Pounding wakes the defenders. Spread the exterior pack's
				# ordinary three-minute attempts across those faster responses.
				if not a.inside and b.barricade > 0 and _under_pressure(inside, outside):
					if (outside.attackers.bsearch(a.id) + s.minute) % 3 != 0: continue
				_zombie(s, a, b, pool)
			if s.simulation_levels.level_at(b.id) != Levels.Level.NEIGHBOURHOOD: return


func _treat(s, b: Dictionary, pool: Pool) -> bool:
	for worker in pool.technicians:
		# A hidden wish to revive never substitutes for the current DNA sample.
		if s.has_skill(worker, "lab_experience") and not s.item_kind(worker, "syringe").is_empty():
			for target in pool.undead:
				if target.human or not s.dna_human_training(target): continue
				if s._try(worker, "revive", target.id): break
				if s.simulation_levels.level_at(b.id) != Levels.Level.NEIGHBOURHOOD: return false
		if worker.busy_until > s.now() or s.item_kind(worker, "dna_extractor").is_empty(): continue
		for target in pool.undead:
			if not target.human and not target.down and target.tagged_until <= s.minute and s._try(worker, "extract", target.id): break
		if s.simulation_levels.level_at(b.id) != Levels.Level.NEIGHBOURHOOD: return false
	for worker in pool.medics:
		if worker.busy_until > s.now(): continue
		var diagnosis: bool = s.has_skill(worker, "diagnosis")
		var patient: Dictionary = {}
		for target in pool.humans:
			if not Planner.needs_first_aid(s, worker, target, diagnosis): continue
			if patient.is_empty() or (target.infected and not patient.infected) or (
					target.infected == patient.infected and target.hp < patient.hp):
				patient = target
		if not patient.is_empty(): s._try(worker, "heal", patient.id)
	return true


func _survivor(s, a: Dictionary, b: Dictionary, pool: Pool, outside: Pool) -> void:
	var enemy := pool.focus(s, a)
	var low: bool = s.npc_full_recovery and a.ap <= 8
	var siege: bool = a.inside and Planner.breach_pressure(outside.attackers.size(), s.barricade_strength(b), pool.builders.size()) >= 0.85
	if low or siege or (not enemy.is_empty() and (a.hp <= 22 or pool.threats.size() >= 2.5 * pool.humans.size())):
		if AI.retreat(s, a, true, siege): return
		if low and (a.inside or a.ap <= 2):
			s._begin_npc_recovery(a)
			return
	if not enemy.is_empty():
		if AI.equip_best(s, a, enemy): return
		if a.inside and a.equipped < 0 and _dump(s, a, pool): return
		if s._try(a, "attack", enemy.id) or s._try(a, "reload"): return
		s._try(a, "attack", enemy.id, {"unarmed":true})
		return
	if a.xp >= 75 and s.npc_planner.train(s, a): return
	if a.prefers_undead and AI.return_to_undeath(s, a): return
	if a.inside:
		_maintain(s, a, b, pool, outside)
		return
	if a in pool.technicians and s.npc_planner._service_revive_point(s, a, b): return
	if AI.retreat(s, a, true): return
	if s.is_building(b) and s._try(a, "enter"): return
	s._wander(a)


func _maintain(s, a: Dictionary, b: Dictionary, pool: Pool, outside: Pool) -> void:
	if b.ruin > 0 and (b.ruin < 3 or pool.mechanics.has(a.id)) and s._try(a, "repair"): return
	if b.generator and b.generator_hp < C.GENERATOR_HP and pool.mechanics.has(a.id) and s._try(a, "repair_generator"): return
	if outside.attackers.size() < 2 or s.barricade_strength(b) >= 8:
		if not b.generator and not s.item_kind(a, "portable_generator").is_empty() and s._try(a, "generator"): return
		if b.generator and b.fuel_until - s.minute < 250 and not s.item_kind(a, "fuel_can").is_empty() and s._try(a, "fuel"): return
	if b.ruin == 0 and pool.builders.has(a.id):
		var target: int = s.npc_planner._shelter_target(s, a, b, pool.people)
		if s.barricade_strength(b) < target and s._try(a, "barricade"): return
	if s.has_doors(b) and not s.doors_closed(b) and s._try(a, "close"): return
	if _dump(s, a, pool): return
	if a in pool.technicians and outside.attackers.size() <= 1:
		for z in outside.undead:
			if s.dna_human_training(z) or (not z.down and z.tagged_until <= s.minute and not s.item_kind(a, "dna_extractor").is_empty()):
				if s._try(a, "leave"): return
	if s.npc_full_recovery and a.ap < C.AP_CAP:
		s._begin_npc_recovery(a)


func _dump(s, a: Dictionary, pool: Pool) -> bool:
	for z in pool.undead:
		if z.down and not z.human and s.nearby(a, z) and s._try(a, "dump", z.id): return true
	return false


func _seek_treatment(s, a: Dictionary, b: Dictionary) -> void:
	if a.xp >= 75 and s.npc_planner.train(s, a): return
	var rot: bool = s.has_skill(a, "brain_rot")
	var goal: Dictionary = s.npc_planner._local_revival_target(s, a, rot)
	if goal.is_empty():
		s._wander(a, true)
	elif b.id != goal.id:
		AI.go(s, a, goal)
	elif a.inside and not rot:
		s._try(a, "leave")
	elif rot and not a.inside:
		if not s._try(a, "enter"): s._try(a, "break")


func _zombie(s, a: Dictionary, b: Dictionary, pool: Pool) -> void:
	var prey: Dictionary = {}
	for target in pool.humans:
		if target.down or not s.nearby(a, target): continue
		if target.id == a.grasp_target:
			prey = target
			break
		if prey.is_empty() or (s.has_skill(a, "scent_fear") and target.hp < prey.hp): prey = target
	if not prey.is_empty():
		s._try(a, AI.zombie_attack(s, a, prey), prey.id, {"unarmed":true})
		return
	if a.xp >= 75 and s.npc_planner.train(s, a): return
	if a.inside:
		if b.generator and s._try(a, "destroy_generator"): return
		if b.ruin < 3 and s.has_skill(a, "ransack") and s._try(a, "ruin" if b.ransack_hits >= 5 else "ransack"): return
	var sight: Dictionary = s.scent_trail_target(a)
	if sight.is_empty(): sight = s._visible_human(a)
	var goal: Dictionary = {}
	if not sight.is_empty():
		goal = s.current_block(sight)
	elif a.memory >= 0 and a.memory_until >= s.minute:
		goal = s.blocks[a.memory]
	else:
		goal = s.nearby_light(a)
	if not goal.is_empty() and b.id != goal.id and AI.go(s, a, goal): return
	if not a.inside and s.is_building(b):
		# A hidden survivor is never a signal. Use visible prey, a live lead
		# or light to direct a siege, just as in detailed hunting.
		if b.barricade > 0:
			if goal.get("id", -1) == b.id and s._try(a, "break"): return
		elif s._try(a, "enter"): return
	if a.inside and not sight.is_empty() and not sight.inside and s._try(a, "leave"): return
	s._wander(a, true)
