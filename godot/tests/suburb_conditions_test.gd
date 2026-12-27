extends SceneTree

const Fixture = preload("res://tests/neighbourhood_fixture.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const SAVE := "user://suburb-conditions.json"
var checks := 0
var failures := 0


func _initialize() -> void:
	for strategic in [false, true]:
		_green_defence(strategic)
		_hold(strategic)
		_collapse(strategic)
		_abandonment(strategic)
		_reclamation(strategic)
		_renewed_pressure(strategic)
	_access()
	_shared_entry()
	_repair_limits()
	_revive_point()
	_trends_and_reload()
	print("Suburb conditions: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _fixture(jobs: Array, zombies: int) -> Fixture:
	var s := Fixture.new()
	s.setup(41, jobs, zombies, "hospital")
	for a: Dictionary in s.actors:
		a.next_think = 481.0
		a.next_trip = 10000
	return s


func _building(s: Fixture, x: int, kind: String, strength := 0) -> Dictionary:
	var b := s.block_at(x, 5)
	b.type = kind
	s.initialize_block(b)
	s.set_barricade_strength(b, strength)
	b.doors = s.has_doors(b)
	return b


func _ruin(s: Fixture, b: Dictionary, age: int) -> void:
	b.ruin = 3
	b.ransack_hits = 5
	b.ruined_at = s.minute - age * 1440


func _begin(s: Fixture, strategic: bool) -> void:
	s.rebuild_geography_index()
	s.begin(true, Vector3i.ZERO if strategic else Fixture.RADII)


func _report(s: Fixture, b: Dictionary, scenario: String) -> Dictionary:
	var r := s.suburb_statistics(b.id)
	_check(not s.illegal and s.turns == 0 and s.population_errors().is_empty(), scenario + " pays AP, respects cooldowns and conserves actors")
	print(JSON.stringify({"scenario":scenario, "mode":"strategic" if s.simulation_levels.level_at(b.id) == Levels.Level.STRATEGIC else "neighbourhood",
		"suburb":r, "commands":s.commands}))
	return r


func _green_defence(strategic: bool) -> void:
	var s := _fixture(["Volunteer", "Consumer"], 0)
	var refuge := _building(s, 8, "hospital", 10)
	var entry := _building(s, 7, "office", 6)
	var builder: Dictionary = s.actors[1]
	builder.human_skills.append("free_running")
	s.actors[2].x = entry.x
	s.actors[2].home = entry.id
	_begin(s, strategic)
	s.advance(120 if strategic else 15)
	_check(refuge.npc_entry == entry.id and entry.npc_ingress and s.current_block(builder) == entry
		and builder.inside and builder.ap == 49 and s.barricade_strength(refuge) == 10,
		"Builder goes to the weak entry by roof before overbuilding")
	s.advance(1440)
	var r := _report(s, refuge, "green_defence")
	_check(r.classification == "GREEN" and r.structural_condition == 1.0 and r.immediate_danger == 0.0
		and r.connected_refuges == 1 and r.vsb_entries == 1 and r.held_safehouses == 2
		and r.equipped_constructors == 1 and r.running_constructors == 1,
		"Two connected safehouses including a street entrance")
	_check(s.current_block(builder) == refuge and builder.inside and s.barricade_strength(refuge) > 10
		and s.barricade_strength(entry) == 10 and s.actors[2].inside, "Builder returns, preserving the non-runner's entrance")
	for e in s.trace:
		if e[2] == "barricade" and e[4] == entry.id:
			_check(e[6] < 10, "No attempt to raise the entry above VSB")
	# A damaged entrance needs another real trip even after the refuge is heavy.
	s.set_barricade_strength(entry, 8)
	s.advance(1440)
	_check(s.barricade_strength(entry) == 10 and s.barricade_strength(refuge) > 10
		and s.suburb_statistics(entry.id).classification == "GREEN", "Maintenance persists across a second day")


func _hold(strategic: bool) -> void:
	var s := _fixture(["Volunteer", "Consumer", "Consumer", "Consumer", "Consumer"], 1)
	var b := _building(s, 9, "hospital", 10)
	b.generator = true
	b.fuel_until = 2000
	for id in range(1, 6):
		s.actors[id].x = 9
		s.actors[id].home = b.id
	s.actors[6].x = 10
	s.actors[6].ap = 9
	_begin(s, strategic)
	_check(s.suburb_statistics(b.id).classification == "GREEN", "Intact garrison starts secure")
	s.advance(30 if strategic else 15)
	_check(s.suburb_statistics(b.id).classification == "YELLOW", "One arriving attacker threatens a larger garrison")
	s.advance(240 if strategic else 60)
	_check(s.commands.has("break") and s.commands.has("barricade") and not s.commands.has("enter")
		and s.barricade_strength(b) >= 7 and s.metrics.deaths == 0 and not s.illegal,
		"Actual maintenance holds off a small attack without sealing in the non-runners")


func _collapse(strategic: bool) -> void:
	var s := _fixture(["Consumer"], 5)
	var b := _building(s, 8, "hospital", 3)
	b.generator = true
	b.generator_hp = 1
	b.fuel_until = 4000
	s.actors[1].hp = 9
	for z in s.actors.slice(2): z.x = 9
	_begin(s, strategic)
	var before := s.suburb_statistics(b.id)
	_check(before.classification == "RED" and before.structural_condition == 1.0 and before.ransackers == 5,
		"Danger can precede structural damage")
	s.advance(120 if strategic else 15)
	_check(s.commands == {"move":5} and s.spatial[b.id].size() == 6, "Pack converges on real light without entering")
	s.advance(600 if strategic else 90)
	var r := _report(s, b, "collapse")
	var order := s.trace.map(func(e): return e[2])
	_check(s.metrics.deaths >= 1 and r.survivors == 0 and b.ruin == 3 and not b.generator
		and r.structural_condition == 0.0, "Defender lost, power destroyed and structure ruined")
	_check(order.has("break") and order.find("break") < order.find("enter") and order.find("enter") < order.find("attack")
		and order.find("attack") < order.find("destroy_generator") and order.find("destroy_generator") < order.find("ransack")
		and order.count("ransack") == 5 and order.rfind("ransack") < order.find("ruin"),
		"Breach, entry, combat, generator destruction and five legal ransacks before ruin")
	_check(s.actors.slice(2).any(func(z): return s.current_block(z).id != b.id), "Hunters disperse from the cleared ruin")


func _abandonment(strategic: bool) -> void:
	var s := _fixture([], 3)
	var b := _building(s, 9, "hospital")
	_ruin(s, b, 5)
	_ruin(s, s.blocks[Fixture.SITE], 5)
	var light := _building(s, 10, "factory")
	light.generator = true
	light.fuel_until = 1500
	var body: Dictionary = s.actors[1]
	body.down = true
	body.dormant = true
	body.hp = 0
	s.actors[2].wants_revive = true
	s.actors[2].busy_until = 1500
	s.actors[3].x = b.x
	s.actors[3].inside = true
	_begin(s, strategic)
	_check(s.suburb_statistics(b.id).classification == "RED", "An occupied ruin can still be dangerous")
	s.advance(123 if strategic else 18)
	var r := _report(s, b, "grey_abandonment")
	_check(r.classification == "GREY" and r.zombie_pressure == 0 and r.immediate_danger == 0.0
		and r.structural_condition == 0.0 and r.repair_ap == 12 and r.seeking == 1 and r.dormant == 1
		and r.functional_resources == 0 and r.departures == 1 and s.current_block(s.actors[3]) == light,
		"Dispersal leaves the ruins, seeker and dormant corpse behind")


func _reclamation(strategic: bool) -> void:
	var s := _fixture(["Volunteer"], 0)
	var hospital := _building(s, 9, "hospital")
	var lab := _building(s, 8, "necrotech_lab")
	_ruin(s, hospital, 3)
	_ruin(s, lab, 2)
	var a: Dictionary = s.actors[1]
	a.inside = false
	a.x = 10
	a.home = s.current_block(a).id
	s.give_item(a, "portable_generator")
	s.give_item(a, "fuel_can")
	_begin(s, strategic)
	_check(s.suburb_statistics(lab.id).classification == "GREY", "No residents before a real crossing")
	s.advance(840 if strategic else 150)
	var r := _report(s, lab, "survivor_reclamation")
	var repairs := s.trace.filter(func(e): return e[2] == "repair")
	_check(repairs.size() == 2 and repairs[0][4] == hospital.id and repairs[0][8] == 4
		and repairs[1][4] == lab.id and repairs[1][8] == 3, "Individual worker pays both age-dependent repairs")
	_check(r.arrivals == 1 and r.survivors == 1 and r.held_safehouses == 1 and r.functional_hospitals == 1
		and r.functional_labs == 1 and r.powered_resources == 1 and r.classification == "GREEN"
		and r.structural_condition == 1.0 and s.powered(hospital) and not s.item_kind(a, "toolbox").is_empty()
		and s.item_kind(a, "fuel_can").is_empty(), "Activity returns with functioning resources and no replacement workers")


func _renewed_pressure(strategic: bool) -> void:
	var s := _fixture(["Volunteer", "Consumer"], 3)
	var b := _building(s, 9, "hospital")
	_ruin(s, b, 1)
	for id in [1, 2]:
		s.actors[id].x = 9
		s.actors[id].home = b.id
	s.give_item(s.actors[1], "portable_generator")
	s.give_item(s.actors[1], "fuel_can")
	for z in s.actors.slice(3):
		z.x = 10
		z.busy_until = 850 if strategic else 550
	_begin(s, strategic)
	s.advance(360 if strategic else 60)
	var restored := s.suburb_statistics(b.id)
	_check(restored.classification == "GREEN" and restored.recent.repaired == 1 and s.powered(b),
		"Local repair and power precede renewed pressure")
	s.advance(30 if strategic else 15)
	var r := _report(s, b, "renewed_pressure")
	_check(r.classification == "RED" and r.arrivals == 3 and r.zombie_pressure == 3 and r.under_siege == 1
		and r.structural_condition == restored.structural_condition and r.immediate_danger > restored.immediate_danger,
		"Real attackers enter from the next suburb without automatically damaging the building")
	s.advance(100 if strategic else 15)
	_check(s.commands.has("break"), "The new arrivals work against the actual wall")


func _access() -> void:
	for blocked in ["non_runner", "unsafe", "gatehouse", "armoury", "ruin"]:
		var s := _fixture(["Volunteer", "Consumer"], 1)
		var b := _building(s, 8, "hospital", 10)
		var entry := _building(s, 7, "office", 10)
		s.actors[1].human_skills.append("free_running")
		s.actors[2].x = 8 if blocked == "non_runner" else 7
		s.actors[3].x = 7 if blocked == "unsafe" else 13
		s.actors[3].busy_until = 1000
		if blocked == "ruin": _ruin(s, entry, 2)
		if blocked in ["gatehouse", "armoury"]:
			b.type = blocked
			b.fort = "Test Fort"
			entry.fort = b.fort
		_begin(s, false)
		s.advance(15)
		_check(s.barricade_strength(b) == 10 and not s.commands.has("barricade"),
			"No heavy work with blocked access or stranded allies: " + blocked)


func _shared_entry() -> void:
	var s := _fixture(["Scout", "Scout"], 0)
	var entry := _building(s, 8, "office", 10)
	var first := _building(s, 7, "hospital", 10)
	var second := _building(s, 9, "police_department", 10)
	for id in [1, 2]:
		var a: Dictionary = s.actors[id]
		a.x = 7 if id == 1 else 9
		a.home = s.current_block(a).id
		a.xp = s.skill_cost(a, "construction")
	_begin(s, false)
	_check(s.suburb_statistics(entry.id).constructors == 0, "No implicit workforce for two ordinary Scouts")
	s.advance(30)
	var r := s.suburb_statistics(entry.id)
	_check(r.constructors == 2 and r.running_constructors == 2 and r.equipped_constructors == 0
		and s.actors[1].xp == 0 and s.actors[2].xp == 0 and not s.illegal, "Real XP buys Construction, never a toolbox")
	_check(first.npc_entry == entry.id and second.npc_entry == entry.id and r.connected_refuges == 2
		and r.heavy == 2 and r.vsb_entries == 1, "Two buildings share one stable VSB entry")
	_ruin(s, entry, 1)
	var walls := s.barricade_strength(first) + s.barricade_strength(second)
	s.advance(45)
	r = s.suburb_statistics(entry.id)
	_check(r.connected_refuges == 0 and r.held_safehouses == 0
		and walls == s.barricade_strength(first) + s.barricade_strength(second),
		"Both refuges stop further reinforcement after their roof link collapses")


func _repair_limits() -> void:
	for missing in ["skill", "toolbox", "AP", "power", "clearance"]:
		var s := _fixture(["Volunteer"], 1)
		var b := _building(s, 8, "bank" if missing == "power" else "hospital")
		_ruin(s, b, 50 if missing == "AP" else 3)
		var a: Dictionary = s.actors[1]
		if missing == "skill": a.human_skills.clear()
		if missing == "toolbox": a.inventory.clear()
		var z: Dictionary = s.actors[2]
		z.x = 8 if missing == "clearance" else 13
		z.inside = missing == "clearance"
		z.busy_until = 900
		_begin(s, false)
		s.advance(15)
		_check(b.ruin == 3 and not s.commands.has("repair") and not s.illegal,
			"Failed reclamation without " + missing)


func _revive_point() -> void:
	var s := _fixture(["NecroTech Lab Assistant"], 1)
	var lab := _building(s, 8, "necrotech_lab", 10)
	var a: Dictionary = s.actors[1]
	a.human_skills.append("lab_experience")
	s.give_item(a, "syringe")
	var z: Dictionary = s.actors[2]
	z.x = 7
	z.wants_revive = true
	z.human_skills = ["construction"]
	var marker := s.current_block(z)
	s.set_graffiti(marker, "Revive point", true)
	_begin(s, false)
	s.advance(33)
	_check(s.metrics.revivals == 1 and s.commands.has("extract") and z.human and z.down
		and s.current_block(a) == marker and s.item_kind(a, "syringe").is_empty()
		and s.suburb_statistics(lab.id).revivifying == 1 and not s.illegal,
		"A real technician leaves shelter, reaches the existing marker, samples and injects")


func _trends_and_reload() -> void:
	var s := _fixture(["Consumer"], 0)
	var b := _building(s, 8, "hospital", 10)
	b.last_breach = s.minute
	_begin(s, false)
	var before := s.suburb_statistics(b.id)
	_check(before.classification == "ORANGE" and before.recent.breached == 1
		and before.immediate_danger == 0.0, "A recent breach affects the band without inventing a standing attacker")
	before.recent.breached = 99
	var loaded := Fixture.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, Fixture.RADII)
	_check(s.save_to(SAVE) == OK and loaded.load_from(SAVE).is_empty()
		and loaded.suburb_statistics(b.id) == s.suburb_statistics(b.id), "No report mutation, exact trend on reload")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var previous := loaded.player()
	for bad in [-1, 0.25, 481, "480", null]:
		data.blocks[b.id].last_breach = bad
		_write(data)
		_check(not loaded.load_from(SAVE).is_empty() and is_same(previous, loaded.player()), "Invalid event rejected before replacement")
	s.advance(360)
	loaded.advance(359)
	_check(loaded.suburb_statistics(b.id).classification == "ORANGE", "Evidence retained within six hours")
	loaded.advance(1)
	_check(loaded.suburb_statistics(b.id).classification == "GREEN" and loaded.suburb_statistics(b.id) == s.suburb_statistics(b.id)
		and s.actors == loaded.actors and s.trace == loaded.trace, "Expiry on the exact minute, unaffected by query or chunking")
	data.version = 8
	data.blocks[b.id].erase("last_breach")
	_write(data)
	_check(loaded.load_from(SAVE).is_empty() and loaded.suburb_statistics(b.id).recent.breached == 0
		and loaded.suburb_statistics(b.id).classification == "GREEN", "v8 invents no missing breach history")
	loaded.configure_simulation_levels(Levels.Mode.LEGACY)
	_check(loaded.suburb_statistics(b.id).is_empty(), "No LEGACY or player-facing colour system")


func _write(data: Dictionary) -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()
