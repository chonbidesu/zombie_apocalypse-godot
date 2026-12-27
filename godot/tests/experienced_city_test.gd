extends SceneTree

const Study = preload("res://tests/experienced_city_trial.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	var reference := _opening(Levels.Mode.LEGACY, "mixed")
	_check(_opening(Levels.Mode.HYBRID, "mixed") == reference, "Matched careers across modes")
	_check(_opening(Levels.Mode.HYBRID, "mixed_whack") == reference, "Whack trial starts identically")
	_opening(Levels.Mode.HYBRID, "survivors")
	_whack()
	_marker("stock", true)
	_marker("stock_routes", false)
	_marker("stock_routes", true)
	_marker("stock_both", true)
	print("Experienced city %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _world(mode: Levels.Mode, size: int) -> Study.Trial:
	var s := Study.Trial.new()
	s.configure_simulation_levels(mode)
	var error := s.start(41, "Private", {"mode":"random", "width":16, "height":16, "counts":{},
		"malls":0, "forts":0, "zoos":0, "survivors":size, "zombies":size})
	_check(error.is_empty(), "Create test city")
	return s


func _opening(mode: Levels.Mode, policy: String) -> Array:
	var s := _world(mode, 80)
	var initial := s.actors.duplicate(true)
	var stream: int = s.rng.state
	_check(s.setup(policy).is_empty(), "All requested purchases were available")
	_check(s.player() == initial[0] and s.rng.state == stream, "Unchanged player and world RNG")
	var expected := {"human8":20, "human3":20, "human0":40}
	if policy == "survivors": expected.zombie0 = 80
	else: expected.merge({"zombie8":20, "zombie3":20, "zombie0":40})
	_check(s.opening == expected, "Exact split by side")
	for a: Dictionary in s.actors:
		if a.id == 0: continue
		var before: Dictionary = initial[a.id]
		var count := int(str(s.tiers[a.id]).right(1))
		_check(a.npc_purchases == count and s.level(a) == count + 1 and a.xp == 0,
			"Purchase count excludes starting skill and leaves no excess XP")
		_check(a.down == before.down and a.dormant == before.dormant and a.hp == before.hp
			and a.ap == before.ap and a.inventory == before.inventory and a.busy_until == before.busy_until,
			"Preserve dormancy, equipment and action economy")
		if not a.human: _check(s.has_skill(a, "ransack") == (count > 0), "Experienced zombies know Ransack")
	_check(s.audit().is_empty() and s.population_errors().is_empty(), "Opening ledgers")
	# Scheduler tickets differ by simulation mode. Compare the careers themselves.
	return s.actors.map(func(a): return [a.id, a.job, a.human_skills, a.zombie_skills, a.xp, a.npc_purchases])


func _room() -> Study.Trial:
	var s := _world(Levels.Mode.LEGACY, 4)
	for x in range(5, 10):
		var b := s.block_at(x, 5)
		b.type = "street"
		s.initialize_block(b)
	for a: Dictionary in s.actors:
		a.x = 0
		a.y = 0
		a.next_think = 10000.0
		if a.id not in [4, 5]: continue
		a.x = 5
		a.y = 5
		a.inside = false
		a.down = false
		a.dormant = false
		a.hp = 50
		a.ap = 50
		a.busy_until = s.now()
		a.inventory.clear()
		a.equipped = -1
	s.rebuild_geography_index()
	s.reindex()
	return s


func _whack() -> void:
	var s := _room()
	var a: Dictionary = s.actors[4]
	var z: Dictionary = s.actors[5]
	a.job = "Firefighter"
	s._setup_player(a, a.job)
	s.give_item(a, "first_aid_kit")
	_check(s.setup("fresh_whack").is_empty(), "Whack opening")
	for cycle in 2:
		for attempt in 15:
			if z.hp < 50: break
			_check(s._try(a, "attack", z.id), "Normal paid hit attempt")
			# Issue this pair's actions manually. Combat can wake both NPCs.
			s.npc_schedule.clear()
			s.advance_steps(10)
		_check(z.hp < 50 and not z.down, "Real damage before healing")
		var xp: int = a.xp
		var ap: int = a.ap
		var items: int = a.inventory.size()
		_check(s._try(a, "attack", z.id) and a.last_action == "heal" and z.hp == 50
			and a.xp == xp + 5 and a.ap == ap - 1 and a.inventory.size() == items - 1,
			"The repeat attack becomes a paid heal on the same wounded zombie")
		_check(not s._try(a, "attack", z.id), "No second action within the cooldown")
		s.npc_schedule.clear()
		s.advance_steps(10)
	_check(s.events.get("whack_heals", 0) == 2 and s.events.get("repeat_heals", 0) == 1
		and s.audit().is_empty(), "Repeated heals pay once per consumed kit")


func _marker(policy: String, patient: bool) -> void:
	var s := _room()
	var a: Dictionary = s.actors[4]
	var z: Dictionary = s.actors[5]
	var marker := s.block_at(8, 5)
	s.set_graffiti(marker, "Revive point", true)
	a.job = "NecroTech Lab Assistant"
	s._setup_player(a, a.job)
	a.npc_known_markers = [marker.id]
	z.x = 8 if patient else 0
	z.human_skills = ["first_aid"]
	z.wants_revive = true
	s.reindex()
	_check(s.setup(policy).is_empty() and s.npc_planner.train(s, a), "Train assistant with an actual syringe")
	s.advance_steps(10)
	_check(s.supply_needed_by(a, "dna_extractor") == (policy == "stock_both"), "Optional keep rule")
	var moved: bool = s.npc_planner._service_revive_point(s, a, s.current_block(a))
	if policy == "stock":
		_check(not moved and a.ap == 50, "Ordinary service ignores an unseen patient at a known marker")
		return
	_check(moved and a.x == 6 and a.ap == 49, "Identical first paid step with or without the distant patient")
	if not patient: return
	for step in 2:
		s.advance_steps(10)
		_check(s.npc_planner._service_revive_point(s, a, s.current_block(a)), "Follow the known route")
	_check(a.x == 8 and a.ap == 47 and not s.dna_human_training(z), "Arrival grants no DNA evidence")
	s.advance_steps(10)
	s._npc_turn(a)
	_check(s.dna_human_training(z) and not z.human, "Ordinary utility selects a sample first")
	s.advance_steps(10)
	s._npc_turn(a)
	_check(z.human and z.down and s.metrics.revivals == 1 and s.item_kind(a, "syringe").is_empty()
		and s.audit().is_empty(), "Revival consumes the syringe and leaves the patient revivifying")
