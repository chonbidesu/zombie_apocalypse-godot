extends "res://tests/suburb_conditions_test.gd"
## Replay the Stage 7 sieges unchanged, then isolate equipment, AP and
## street access under the same policy at all three simulation levels.

const Shelter = preload("res://scripts/shelter_work.gd")
const AI = preload("res://scripts/npc_ai.gd")


func _fixture(jobs: Array, zombies: int) -> Fixture:
	var s := super._fixture(jobs, zombies)
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	return s


func _initialize() -> void:
	for strategic in [false, true]:
		_green_defence(strategic)
		_hold(strategic)
		_collapse(strategic)
		_reclamation(strategic)
	_access()
	_repair_limits()
	for mode in ["legacy", "active", "neighbourhood", "strategic"]:
		_pipe(mode)
		_entry(mode)
		_evacuate(mode)
		_evacuate(mode, false)
		_recover(mode)
	_budget()
	_link_loss()
	_tool_limits()
	_memory()
	_reload()
	print("B8 shelter %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _start(s: Fixture, mode: String) -> void:
	s.rebuild_geography_index()
	var radius := Vector3i.ZERO if mode == "strategic" else Fixture.RADII
	s.begin(mode != "legacy", Vector3i(15, 15, 15) if mode == "active" else radius)


func _audit(s: Fixture, mode: String) -> void:
	_check(not s.illegal and s.population_errors().is_empty(), mode + " legal prices, cooldowns and roster")
	if mode in ["neighbourhood", "strategic"]: _check(s.turns == 0, mode + " remains collective")


func _pipe(mode: String) -> void:
	var found := 0
	var searches := 0
	for seed_value in range(1, 17):
		var s := _fixture(["Firefighter"], 0)
		s.rng.seed = seed_value
		s.world_seed = seed_value
		var home := _building(s, 8, "office")
		_building(s, 9, "factory")
		var a: Dictionary = s.actors[1]
		a.next_trip = s.minute
		_start(s, mode)
		# Inspect the actual placement before another supply trip can start.
		for minute in 360:
			s.advance(1)
			if home.barricade: break
		_audit(s, mode)
		_check(s.commands.has("search"), mode + " seeks hardware on a quiet street")
		searches += s.commands.get("search", 0)
		if home.barricade:
			found += 1
			_check(s.barricade_strength(home) == 1 and a.inside and s.current_block(a) == home
				and s.item_kind(a, "length_of_pipe").is_empty() and a.xp == 0,
				mode + " one real pipe consumed at home without Construction or XP")
	_check(found > 0 and found < 16, mode + " real search successes and misses " + str(found))
	print(JSON.stringify({"scenario":"pipe", "mode":mode, "trials":16, "starts":found, "searches":searches}))


func _entry(mode: String) -> void:
	var s := _fixture(["Volunteer", "Consumer"], 0)
	var home := _building(s, 8, "hospital", 10)
	var entry := _building(s, 7, "office", 6)
	s.actors[1].human_skills.append("free_running")
	var walker: Dictionary = s.actors[2]
	walker.inside = false
	walker.busy_until = 10000
	_start(s, mode)
	s.advance(180)
	_check(s.barricade_strength(home) == 10, mode + " non-runner on doorstep keeps street access")
	walker.x = entry.x
	s.reindex()
	s.advance(1440)
	_check(s.barricade_strength(home) >= 17 and home.npc_entry == entry.id and entry.npc_ingress
		and s.barricade_strength(entry) == 10 and s.current_block(s.actors[1]) == home,
		mode + " VSB street link and EHB refuge " + str(s.commands))
	for e in s.trace:
		if e[2] == "barricade" and e[4] == entry.id: _check(e[6] < 10, mode + " final entrance preserved")
	_audit(s, mode)


func _evacuate(mode: String, roof := true) -> void:
	var s := _fixture(["Volunteer"], 5)
	var b := _building(s, 8, "office", 1)
	var refuge := _building(s, 7, "hospital", 9)
	b.last_breach = s.minute
	if roof: s.actors[1].human_skills.append("free_running")
	for z in s.actors.slice(2): z.busy_until = 10000
	_start(s, mode)
	s.advance(140)
	_check(s.current_block(s.actors[1]) == refuge and s.actors[1].inside and s.barricade_strength(b) == 1,
		mode + " abandons hopeless defence, roof " + str(roof))
	_audit(s, mode)


func _recover(mode: String) -> void:
	var s := _fixture(["Volunteer"], 1)
	_building(s, 8, "office", 10)
	var lab := _building(s, 9, "necrotech_lab")
	_ruin(s, lab, 4)
	var z: Dictionary = s.actors[2]
	z.x = 10
	z.busy_until = 10000
	var a: Dictionary = s.actors[1]
	s.give_item(a, "portable_generator")
	s.give_item(a, "fuel_can")
	_start(s, mode)
	_check(Shelter.reclaim_target(s, a, s.current_block(a)).id == lab.id, mode + " unseen street gives no warning")
	z.x = 9
	s.reindex()
	_check(Shelter.reclaim_target(s, a, s.current_block(a)).is_empty(), mode + " no repair under pressure")
	z.x = 13
	s.reindex()
	s.advance(720)
	_check(lab.ruin == 0 and lab.barricade and s.powered(lab) and a.home == lab.id
		and s.trace.any(func(e): return e[2] == "repair" and e[8] == 5),
		mode + " reclaims damaged lab with full repair debt " + str(s.commands))
	print(JSON.stringify({"scenario":"lab", "mode":mode, "powered":s.powered(lab),
		"strength":s.barricade_strength(lab), "commands":s.commands}))
	_audit(s, mode)


func _budget() -> void:
	var s := _fixture(["Volunteer"], 0)
	var a: Dictionary = s.actors[1]
	var b := _building(s, 8, "office", 6)
	_begin(s, true)
	a.ap = 16
	_check(not Shelter.defend(s, a, b, [a]), "Quiet upgrade preserves the AP reserve")
	a.ap = 50
	b.unbarricadable = true
	_check(not Shelter.defend(s, a, b, [a]), "No attempt in an unbarricadable building")
	b.unbarricadable = false
	a.hp = 15
	_check(Shelter.defend(s, a, b, [a]) and a.ap == 49, "Wounded builder can still reinforce from safety")


func _link_loss() -> void:
	var s := _fixture(["Volunteer"], 1)
	var a: Dictionary = s.actors[1]
	a.human_skills.append("free_running")
	var home := _building(s, 8, "hospital", 17)
	var entry := _building(s, 7, "office", 10)
	home.npc_entry = entry.id
	entry.npc_ingress = true
	s.actors[2].x = 7
	_begin(s, true)
	_check(not Shelter.defend(s, a, home, [a]), "No heavy work through a contested entrance")
	s.actors[2].x = 13
	s.reindex()
	_ruin(s, entry, 3)
	_check(not Shelter.defend(s, a, home, [a]), "A ruined link cannot support EHB work")
	var alternate := _building(s, 9, "office", 10)
	_check(Shelter.defend(s, a, home, [a]) and home.npc_entry == alternate.id and alternate.npc_ingress,
		"Revalidate a two-way alternative before resuming protection")


func _tool_limits() -> void:
	var s := _fixture(["Firefighter"], 0)
	var a: Dictionary = s.actors[1]
	var home := _building(s, 8, "office")
	var factory := _building(s, 7, "factory")
	a.next_trip = s.minute
	_begin(s, false)
	a.ap = 29
	_check(not s.npc_planner.supplies.pipe_trip(s, a, home), "Expedition leaves AP for XP and supplies")
	a.ap = 50
	s.set_barricade_strength(factory, 11)
	_check(not s.npc_planner.supplies.pipe_trip(s, a, home), "No trip to an inaccessible source")
	s.give_item(a, "length_of_pipe")
	_check(not s.npc_can_spare(a, s.item_kind(a, "length_of_pipe")), "Keep the only usable pipe alongside an axe")
	s.set_barricade_strength(home, 1)
	_check(not Shelter.defend(s, a, home, [a]), "A pipe cannot reinforce")
	s.set_barricade_strength(factory, 0)
	_ruin(s, factory, 10)
	a.human_skills.append("construction")
	s.give_item(a, "toolbox")
	a.ap = 23
	_check(Shelter.reclaim_target(s, a, home).is_empty(), "Trip, debt and return exceed available AP")
	a.ap = 25
	_check(Shelter.reclaim_target(s, a, home).get("id") == factory.id, "Full repair and withdrawal funded")


func _memory() -> void:
	var s := _fixture(["Firefighter", "Consumer"], 0)
	var b := _building(s, 8, "office", 6)
	var quiet := _building(s, 7, "office", 7)
	var street := s.block_at(8, 6)
	var a: Dictionary = s.actors[1]
	_begin(s, true)
	s.npc_planner.supplies.observe(s, a, b, 0)
	a.y = 6
	a.inside = false
	s.reindex()
	_check(AI.local_refuge(s, a, street).id == b.id, "Recent shared shelter beats a slightly stronger unknown wall")
	s.actors[2].x = quiet.x
	s.reindex()
	_check(AI.local_refuge(s, a, street).id == b.id, "Moving unseen residents does not change the decision")


func _reload() -> void:
	var s := _fixture(["Volunteer"], 0)
	_begin(s, true)
	s.advance(120)
	var copy := Fixture.new()
	copy.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	copy.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i.ZERO)
	_check(s.actors[1].get("ap_session", {}).get("primary") == "reinforce" and s.save_to(SAVE) == OK
		and copy.load_from(SAVE).is_empty(), "Live reinforcement job reloads")
	s.trace.clear()
	s.advance(60)
	copy.advance(60)
	_check(s.trace == copy.trace and s.actors == copy.actors, "Same paid reinforcement after reload")
