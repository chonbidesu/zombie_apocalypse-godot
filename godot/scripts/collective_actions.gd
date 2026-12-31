extends RefCounted
## Block work on the simulation owner. Each pool lasts one dispatch and contains
## references to real residents. No pooled AP, damage, inventory or new actors.

const C = preload("res://scripts/catalog.gd")
const AI = preload("res://scripts/npc_ai.gd")
const Hunt = preload("res://scripts/npc_utility/zombie_session.gd")
const Revival = preload("res://scripts/npc_utility/revival_expedition.gd")
const Field = preload("res://scripts/npc_utility/field_work.gd")
const Combat = preload("res://scripts/npc_utility/combat_expedition.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Planner = preload("res://scripts/npc_utility/planner.gd")
const ShelterWork = preload("res://scripts/shelter_work.gd")
const CONTACT_STEPS := C.CLOCK_STEPS_PER_MINUTE
const WORK_STEPS := 3 * CONTACT_STEPS

var _level := Levels.Level.NEIGHBOURHOOD
var _purpose := "neighbourhood"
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
		if levels.level_at(int(entry[0])) == _level:
			_pending[int(entry[0])] = int(entry[1])


func cancel(site: int) -> void:
	_pending.erase(site)


## Both assessments and follow-ups fall on whole minutes. Consult the live
## queue so promotions, interval changes and restored work apply immediately.
func _next_round(minute: int, assessment: int) -> int:
	if _pending.is_empty() or assessment == minute + 1: return assessment * CONTACT_STEPS
	return mini(assessment * CONTACT_STEPS, _pending.values().min())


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

	func include(s, a: Dictionary, invited := true) -> void:
		people.append(a)
		if a.human:
			if not a.down: humans.append(a)
		else:
			undead.append(a)
			if not a.down and not a.wants_revive: threats.append(a)
		if not invited or a.dormant or s._npc_due(a) > s.clock_step or a.busy_until > s.now(): return
		if s.npc_is_offline(a):
			if a.get("recovery_mode", "") == "": s._begin_npc_recovery(a)
			return
		if a.get("recovery_mode", "") != "": a.recovery_mode = ""
		if a.has("ap_session") and s.behaviour_policy == s.BehaviourPolicy.REVISED: s.sessions.begin(s, a)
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


## Both inactive levels settle exactly the same actors and actions. The
## scheduler decides whether the returned delay warrants a follow-up.
func resolve_block(s, site: int, invited: Dictionary = {}) -> int:
	if s.simulation_levels.level_at(site) != _level: return 0
	s.advance_inactive_block(site, s.clock_step)
	var inside := Pool.new()
	var outside := Pool.new()
	# A supplementary turn in contact must not make the other side passive.
	# Match only the original invitees, never a transitive chain of responders.
	var responses := {}
	if _level == Levels.Level.STRATEGIC and not invited.is_empty():
		for id in invited:
			var worker: Dictionary = s.actors[id]
			if worker.down or worker.wants_revive: continue
			responses[Vector2i(int(worker.inside), int(not worker.human))] = true
			if worker.last_action in ["break", "barricade"]:
				responses[Vector2i(int(not worker.inside), int(not worker.human))] = true
	for id: int in s.spatial.get(site, []):
		var a: Dictionary = s.actors[id]
		var ready := invited.is_empty() or invited.has(id)
		if not ready and not a.down and not a.wants_revive:
			ready = responses.has(Vector2i(int(a.inside), int(a.human)))
		if id != 0: (inside if a.inside else outside).include(s, a, ready)
	if inside.available.is_empty() and outside.available.is_empty(): return 0
	# The resolver owns every roll. Scope its stream to this site and step.
	var detailed_rng: RandomNumberGenerator = s.rng
	s.rng = s.abstract_rng(site, s.clock_step, _purpose)
	var before: int = s.metrics.npc_actions
	resolving = true
	_resolve(s, s.blocks[site], inside, outside)
	resolving = false
	s.rng = detailed_rng
	rounds += 1
	actions += s.metrics.npc_actions - before
	if not invited.is_empty() or s.simulation_levels.level_at(site) != _level: return 0
	var delay := mini(_continuation(s, inside), _continuation(s, outside))
	if _under_pressure(inside, outside) and delay == WORK_STEPS:
		return CONTACT_STEPS
	return delay if delay <= WORK_STEPS else 0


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
		if pool.available.size() >= 2: s.world_events.consider(s, b, pool, outside)
		for a in pool.available:
			if a.down and s.minute >= a.ready_at:
				if not s.npc_planner.train_before_standing(s, a): s._try(a, "stand")
		if not _treat(s, b, pool): return
		pool.rank_threats(s)
		# Rotate initiative rather than always resolving the lower survivor IDs first.
		var first: int = s.rng.randi_range(0, pool.available.size() - 1)
		for offset in pool.available.size():
			var a: Dictionary = pool.available[(first + offset) % pool.available.size()]
			if a.down or a.busy_until > s.now() or s.current_block(a).id != b.id: continue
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
			if s.simulation_levels.level_at(b.id) != _level: return


func _treat(s, b: Dictionary, pool: Pool) -> bool:
	if s.behaviour_policy == s.BehaviourPolicy.REVISED:
		for a in pool.available:
			if not a.human or a.down or a.busy_until > s.now(): continue
			if a.infected and s._try(a,"heal",a.id): continue
			if Combat.active(a) or Revival.active(a):
				# Reassess the outing once, in ordinary rotating initiative.
				pool.technicians.erase(a)
				pool.medics.erase(a)
				continue
			if a.inside and a.xp >= 75 and not a.has("field_site") and s.npc_planner.train(s, a, pool.people): continue
			if Field.turn(s, a, b, pool.people) or Combat.care(s, a, b, pool.people):
				if s.simulation_levels.level_at(b.id) != _level: return false
	for worker in pool.technicians:
		if worker.busy_until > s.now(): continue
		# A hidden wish to revive never substitutes for the current DNA sample.
		if s.has_skill(worker, "lab_experience") and not s.item_kind(worker, "syringe").is_empty():
			for target in pool.undead:
				if target.human or not s.dna_human_training(target): continue
				if s._try(worker, "revive", target.id): break
				if s.simulation_levels.level_at(b.id) != _level: return false
		if worker.busy_until > s.now() or s.item_kind(worker, "dna_extractor").is_empty(): continue
		if not worker.inside and s.behaviour_policy == s.BehaviourPolicy.REVISED: continue
		for target in pool.undead:
			if not target.human and not target.down and target.tagged_until <= s.minute and s._try(worker, "extract", target.id): break
		if s.simulation_levels.level_at(b.id) != _level: return false
	for worker in pool.medics:
		if worker.busy_until > s.now(): continue
		var diagnosis: bool = s.has_skill(worker, "diagnosis")
		var patient: Dictionary = {}
		for target in pool.humans:
			if not Planner.needs_first_aid(s, worker, target, diagnosis): continue
			if not worker.inside and worker.id != target.id and s.behaviour_policy == s.BehaviourPolicy.REVISED and not Field.budget(s, worker, b, "heal"): continue
			if patient.is_empty() or (target.infected and not patient.infected) or (
					target.infected == patient.infected and target.hp < patient.hp):
				patient = target
		if not patient.is_empty(): s._try(worker, "heal", patient.id)
	return true


func _survivor(s, a: Dictionary, b: Dictionary, pool: Pool, outside: Pool) -> void:
	if Revival.active(a) and Revival.resume(s, a, b): return
	if Combat.active(a) and Combat.resume(s, a, b): return
	if s.behaviour_policy == s.BehaviourPolicy.REVISED and Planner.Team.turn(s, a, b, pool.people): return
	var enemy := pool.focus(s, a)
	if not enemy.is_empty() and not a.inside and s.behaviour_policy == s.BehaviourPolicy.REVISED and Combat.marked(a, b):
		Field.withdraw(s, a, b)
		return
	if not enemy.is_empty() and s.behaviour_policy == s.BehaviourPolicy.REVISED and Field.avoid_fight(s, a, b): return
	var low: bool = s.npc_full_recovery and a.ap <= 8
	var siege: bool = a.inside and Planner.breach_pressure(outside.attackers.size(), s.barricade_strength(b), pool.builders.size()) >= 0.85
	if a.inside and not outside.undead.is_empty() and s.behaviour_policy == s.BehaviourPolicy.REVISED:
		siege = siege or ShelterWork.losing(s, b, pool.people, Field.street_danger(s, b, true))
	if low or siege or (not enemy.is_empty() and (a.hp <= 22 or pool.threats.size() >= 2.5 * pool.humans.size())):
		if not low and s.world_events.evacuate(s, a, b): return
		if AI.retreat(s, a, true, siege): return
		if low and (a.inside or a.ap <= 2):
			s._begin_npc_recovery(a)
			return
	if not enemy.is_empty():
		if AI.equip_best(s, a, enemy): return
		if a.inside and a.equipped < 0 and _dump(s, a, pool): return
		if s._try(a, "attack", enemy.id) or s._try(a, "reload"): return
		if s.behaviour_policy == s.BehaviourPolicy.ORIGINAL: s._try(a, "attack", enemy.id, {"unarmed":true})
		elif a.inside: Field.escape_room(s, a, b)
		else: Field.withdraw(s, a, b)
		return
	if s.behaviour_policy == s.BehaviourPolicy.ORIGINAL and a.xp >= 75 and s.npc_planner.train(s, a): return
	if a.prefers_undead and AI.return_to_undeath(s, a): return
	if s.world_events.guide(s, a, b): return
	if s.behaviour_policy == s.BehaviourPolicy.REVISED and a.inside and not siege:
		if ShelterWork.defend(s, a, b, pool.people): return
	if s.behaviour_policy == s.BehaviourPolicy.REVISED and not siege and outside.threats.is_empty():
		if Planner.Team.ready_to_rest(s, a, b):
			s._begin_npc_recovery(a)
			return
		if s.sessions.resume_trip(s, a, b): return
		if not a.inside and ShelterWork.patrol(s,a,b): return
	if a.inside:
		_maintain(s, a, b, pool, outside)
		return
	_outside(s, a, b, pool)


func _outside(s, a: Dictionary, b: Dictionary, pool: Pool) -> void:
	s.observe_npc_landmarks(a)
	if a in pool.technicians and s.npc_planner._service_revive_point(s, a, b): return
	if a.supply_goal >= 0 and s.npc_planner.supplies.run_trip(s, a, b): return
	if ShelterWork.reclaim(s, a, b): return
	if AI.retreat(s, a, true): return
	if _travel(s, a, b): return
	s._wander(a)


func _maintain(s, a: Dictionary, b: Dictionary, pool: Pool, outside: Pool) -> void:
	if b.ruin > 0 and s.behaviour_policy == s.BehaviourPolicy.ORIGINAL and (b.ruin < 3 or pool.mechanics.has(a.id)) and s._try(a, "repair"): return
	if b.generator and b.generator_hp < C.GENERATOR_HP and pool.mechanics.has(a.id) and s._try(a, "repair_generator"): return
	# Take supplies to a visible damaged service building before installing
	# them in an ordinary room. A siege or unfinished trip takes precedence.
	if s.behaviour_policy == s.BehaviourPolicy.ORIGINAL and b.ruin == 0 and outside.threats.is_empty() and pool.mechanics.has(a.id) \
			and not s.item_kind(a, "portable_generator").is_empty() and not ShelterWork.service(b.type) \
			and ShelterWork.reclaim(s, a, b, true): return
	if outside.attackers.size() < 2 or s.barricade_strength(b) >= 8:
		if not b.generator and not s.item_kind(a, "portable_generator").is_empty() and s._try(a, "generator"): return
		if b.generator and b.fuel_until - s.minute < 250 and not s.item_kind(a, "fuel_can").is_empty() and s._try(a, "fuel"): return
	if s.behaviour_policy == s.BehaviourPolicy.ORIGINAL and b.ruin == 0 and pool.builders.has(a.id):
		var target: int = s.npc_planner._shelter_target(s, a, b, pool.people, true)
		if s.barricade_strength(b) < target and s._try(a, "barricade"): return
	if s.has_doors(b) and not s.doors_closed(b) and s._try(a, "close"): return
	if _dump(s, a, pool): return
	if s.behaviour_policy == s.BehaviourPolicy.REVISED and Field.seek_sample(s, a, b): return
	if a in pool.technicians and outside.attackers.size() <= 1:
		for z in outside.undead:
			if s.behaviour_policy == s.BehaviourPolicy.REVISED:
				var patient: bool = not z.human and s.dna_human_training(z) and s.has_skill(a, "lab_experience") and not s.item_kind(a, "syringe").is_empty()
				if (patient or Field.can_sample(s, a, z)) and Field.depart(s, a, b): return
				continue
			if s.dna_human_training(z) or (not z.down and z.tagged_until <= s.minute and not s.item_kind(a, "dna_extractor").is_empty()):
				if s._try(a, "leave"): return
	if s.behaviour_policy == s.BehaviourPolicy.REVISED:
		if a in pool.technicians and s.npc_planner._service_revive_point(s, a, b): return
		if Revival.depart(s, a, b): return
		if s.npc_planner.supplies.lab_trip(s, a, b): return
		if Combat.quiet(s, a, b): return
	if outside.threats.is_empty() and a.ap > 8:
		s.observe_npc_landmarks(a)
		if s.behaviour_policy == s.BehaviourPolicy.ORIGINAL and a in pool.technicians and s.npc_planner._service_revive_point(s, a, b): return
		if s.behaviour_policy == s.BehaviourPolicy.ORIGINAL and b.ruin == 0 and pool.builders.has(a.id) and ShelterWork.maintain_entry(s, a, b): return
		if a.supply_goal >= 0 and s.npc_planner.supplies.run_trip(s, a, b): return
		if b.ruin == 0:
			if ShelterWork.reclaim(s, a, b): return
			if s.behaviour_policy == s.BehaviourPolicy.REVISED and ShelterWork.patrol(s,a,b): return
			if s.behaviour_policy == s.BehaviourPolicy.REVISED and pool.humans.size() == 1 and AI.join_refuge(s, a, b): return
		elif b.ruin >= 3 and _level == Levels.Level.STRATEGIC:
			if AI.retreat(s, a, true, true) or _travel(s, a, b): return
		if (_level == Levels.Level.STRATEGIC or pool.builders.has(a.id) or s.has_skill(a, "lab_experience") \
				or (s.behaviour_policy == s.BehaviourPolicy.REVISED and Planner.Aid.trained(a))) \
				and _resupply(s, a, b): return
	if s.npc_full_recovery and a.ap < C.AP_CAP:
		s._begin_npc_recovery(a)


func _resupply(s, a: Dictionary, b: Dictionary) -> bool:
	if a.ap < 13 or s.minute < a.next_trip: return false
	var kind: String = s.wanted_supply(a)
	if kind == "syringe" and s.behaviour_policy == s.BehaviourPolicy.REVISED: return false
	if kind.is_empty(): return false
	if not s.acquisition_reason(a).is_empty():
		if s.behaviour_policy == s.BehaviourPolicy.ORIGINAL or Planner.Supplies.cleanup_item(s, a).is_empty(): return false
	var supplies = s.npc_planner.supplies
	supplies.observe(s, a, b, 0)
	var choice: Vector2 = supplies.choose_site(s, a, b, kind, 0.0)
	if choice.x < 0: return false
	a.supply_kind = kind
	a.supply_goal = int(choice.x)
	return supplies.run_trip(s, a, b)


# Strategic work can extend an exhausted local search across suburb borders.
func _travel(_s, _a: Dictionary, _b: Dictionary) -> bool:
	return false


func _dump(s, a: Dictionary, pool: Pool) -> bool:
	for z in pool.undead:
		if z.down and not z.human and s.nearby(a, z) and s._try(a, "dump", z.id): return true
	return false


func _seek_treatment(s, a: Dictionary, b: Dictionary) -> void:
	s.observe_npc_landmarks(a)
	if a.xp >= 75 and s.npc_planner.train(s, a): return
	var rot: bool = s.has_skill(a, "brain_rot")
	if s.behaviour_policy == s.BehaviourPolicy.REVISED and not rot and b.revive_point and not a.inside: return
	var goal: Dictionary = s.npc_planner._local_revival_target(s, a, rot)
	if goal.is_empty():
		s._wander(a, true)
	elif b.id != goal.id:
		if not AI.go(s, a, goal, "treatment") and s.behaviour_policy == s.BehaviourPolicy.REVISED and a.ap >= s.cost(a, "move"):
			Hunt.abandon(s, a, goal)
	elif a.inside and not rot:
		s._try(a, "leave")
	elif rot and not a.inside:
		if s.behaviour_policy == s.BehaviourPolicy.REVISED and Hunt.locked(s, a, b):
			Hunt.abandon(s, a, b)
			s._wander(a, true)
			return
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
		_attack_prey(s, a, prey, pool)
		return
	if a.xp >= 75 and s.npc_planner.train(s, a): return
	if a.inside:
		if b.generator and s._try(a, "destroy_generator"): return
		if b.ruin < 3 and s.has_skill(a, "ransack") and s._try(a, "ruin" if b.ransack_hits >= 5 else "ransack"): return
	_hunt(s, a, b)


func _attack_prey(s, a: Dictionary, prey: Dictionary, pool: Pool) -> void:
	if pool.threats.size() <= pool.humans.size() and AI.can_call(s, a, pool.people):
		var bellow: bool = s.has_skill(a, "bellow") and (
			(pool.humans.size() >= 25 and a.ap >= 10) or not s.has_skill(a, "feeding_groan"))
		var call := Hunt.support_call(s, a, pool.humans.size()) if s.behaviour_policy == s.BehaviourPolicy.REVISED else ("bellow" if bellow else "groan")
		if not call.is_empty() and s._try(a, call):
			a.next_groan = s.minute + 180
			return
	s._try(a, AI.zombie_attack(s, a, prey), prey.id, {"unarmed":true})


func _hunt(s, a: Dictionary, b: Dictionary) -> void:
	var revised: bool = s.behaviour_policy == s.BehaviourPolicy.REVISED
	var sight: Dictionary = Hunt.trail(s,a) if revised else s.scent_trail_target(a)
	if sight.is_empty(): sight = s._visible_human(a)
	var goal: Dictionary = {}
	if not sight.is_empty():
		goal = s.current_block(sight)
	elif a.memory >= 0 and a.memory_until >= s.minute:
		goal = s.blocks[a.memory]
	else:
		if s.world_events.guide(s, a, b): return
		goal = s.nearby_light(a)
		if goal.get("id", -1) == a.avoid_site and a.avoid_until > s.minute:
			goal = {}
	if revised and sight.is_empty() and not goal.is_empty() and s.npc_site_visible(a, goal) \
			and (not Hunt.investigate(s, a, goal) or (a.inside and b.id == goal.id)):
		Hunt.abandon(s, a, goal)
		goal = {}
	if not goal.is_empty() and b.id != goal.id:
		if revised and not Hunt.can_reach(s, a, goal): return
		if AI.go(s, a, goal, "hunt", sight.get("id", -1)): return
		if revised:
			Hunt.abandon(s, a, goal)
			goal = {}
	_investigate(s, a, b, sight, goal)


func _investigate(s, a: Dictionary, b: Dictionary, sight: Dictionary, goal: Dictionary) -> void:
	var revised: bool = s.behaviour_policy == s.BehaviourPolicy.REVISED
	var cleared: bool = b.id == a.avoid_site and s.minute < a.avoid_until
	if not a.inside and s.is_building(b) and (not goal.is_empty() or (not cleared and b.ruin < 3)) \
			and (not revised or not sight.is_empty() or Hunt.investigate(s, a, b)):
		if b.barricade > 0 and s._try(a, "break"): return
		if revised and a.ap < s.cost(a, "enter"): return
		if s._try(a, "enter"): return
	if a.memory == b.id: a.memory = -1
	# An empty room or locked door exhausts this lead. A new sighting or
	# call can still override avoidance. Do not keep following the same light.
	if s.is_building(b) and not cleared and not (revised and Hunt.stalled(s, a, b)):
		if revised: Hunt.abandon(s, a, b)
		else:
			a.avoid_site = b.id
			a.avoid_until = s.minute + (2 * s.strategic.interval_minutes if _level == Levels.Level.STRATEGIC else 90)
	if a.inside and not sight.is_empty() and not sight.inside and s._try(a, "leave"): return
	if revised and a.ap < s.cost(a, "move") + s.cost(a, "attack"): return
	if not a.inside:
		var best: Dictionary = {}
		var score := 0
		for site: Dictionary in s.npc_local_sites(a):
			if site.id == b.id or site.ruin >= 3 or not s.is_building(site): continue
			if site.id == a.avoid_site and s.minute < a.avoid_until: continue
			if revised and (Hunt.stalled(s, a, site) or not s.navigation.are_points_connected(b.id, site.id, false)): continue
			# Prefer a visible siege to another empty doorway. Only the
			# street is visible here, never the occupants of the refuge.
			var value := 0
			if site.barricade > 0:
				value = 3 + mini(3, Planner._outside_hostiles(s, site))
			elif not s.doors_closed(site) or s.has_skill(a, "memories"):
				value = 2
			# An ordered neighbour scan otherwise cycles through the first
			# two open doors indefinitely. Keep siege priority on every hop.
			if revised and value == 2 and a.npc_signal == "explore" and not a.route.is_empty(): continue
			if value > score or (revised and value == 2 and score == 2 and s.rng.randf() < 0.5):
				score = value
				best = site
		if not best.is_empty() and AI.go(s, a, best, "hunt"): return
	if not _travel(s, a, b): s._wander(a, true)
