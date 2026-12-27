extends SceneTree

const Sim = preload("res://scripts/simulation.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Fixture = preload("res://tests/neighbourhood_fixture.gd")
const SAVE := "user://strategic.json"
const COPY := "user://strategic-copy.json"

var checks := 0
var failures := 0


func _initialize() -> void:
	_geography()
	_statistics()
	_migration()
	_knowledge()
	_survivors()
	_reconciliation()
	_boundaries()
	_weeks()
	print("Strategic: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok


func _grid(humans: int, zombies: int, width := 20, height := 10) -> Fixture:
	var s := Fixture.new()
	s.configure_simulation_levels(Levels.Mode.LEGACY)
	var error := s.start(23, "Private", {"mode":"random", "width":width, "height":height,
		"counts":{}, "malls":0, "forts":0, "zoos":0, "survivors":humans, "zombies":zombies})
	assert(error.is_empty())
	for a: Dictionary in s.actors:
		a.x = 0 if a.id == 0 else 9
		a.y = 0 if a.id == 0 else 5
		a.home = s.current_block(a).id
		a.inside = false
		a.inventory.clear()
		a.equipped = -1
		a.human_skills = []
		a.zombie_skills = []
		a.dormant = false
		a.down = false
		a.hp = 50
		a.next_think = 481.0
	return s


func _building(s: Fixture, x: int, y: int, kind := "hospital") -> Dictionary:
	var site := s.block_at(x, y)
	site.type = kind
	s.initialize_block(site)
	return site


func _begin(s: Fixture) -> void:
	s.rebuild_geography_index()
	s.begin(true, Vector3i.ZERO)


func _geography() -> void:
	var s := _grid(0, 0, 23, 11)
	_begin(s)
	var index := s.strategic.index
	var areas := []
	for r in index.regions: areas.append(r.sites.size())
	_check(areas == [100, 100, 30, 10, 10, 3] and index.by_site[252] == 5
		and index.regions[5].name == "District 03-02", "Clipped row, column and corner")
	_check(index.regions[5].exits.size() == 3 and not index.regions[0].exits.has(2)
		and index.regions[5].exits.has(1), "Directed neighbours include diagonal steps but never wrap")
	s.advance(3 * 1440)
	_check(s.strategic.assessments == 0 and s.strategic.rounds == 0 and s.actors.size() == 1
		and index.statistics(s, 5).total == 0, "Empty suburbs produce neither work nor residents")
	if not _check(s.start(4815, "Private", {"mode":"malton", "survivors":0, "zombies":0}).is_empty(), "Original Malton loads"): return
	index = s.strategic.index
	var exact := index.regions.size() == 100
	for b: Dictionary in s.blocks:
		exact = exact and index.regions[index.by_site[b.id]].name == b.suburb
	_check(exact and index.regions[index.by_site[4879]].name == "Peppardville", "Every original suburb label retained")
	s.blocks[0].suburb = s.blocks[10].suburb
	s.configure_simulation_levels(Levels.Mode.HYBRID)
	index = s.strategic.index
	_check(index.by_site[0] == index.by_site[10] and index.by_site[0] != index.by_site[1],
		"Membership follows source metadata even across a grid line")


func _statistics() -> void:
	var s := _grid(2, 5)
	var lab := _building(s, 9, 5, "necrotech_lab")
	lab.generator = true
	lab.fuel_until = 481
	s.set_barricade_strength(lab, 9)
	s.set_graffiti(s.block_at(9, 4), "Revive point", true)
	var ruin := _building(s, 8, 4)
	ruin.ruin = 3
	ruin.ransack_hits = 5
	var medic: Dictionary = s.actors[1]
	medic.inside = true
	medic.human_skills = ["lab_experience"]
	s.give_item(medic, "syringe")
	s.actors[3].inside = true
	s.actors[4].wants_revive = true
	for id in [5, 6, 7]:
		s.actors[id].down = true
		s.actors[id].hp = 0
	s.actors[6].dormant = true
	s.actors[7].human = true
	_begin(s)
	var index := s.strategic.index
	var stats := s.suburb_statistics(lab.id)
	_check(stats.total == 7 and stats.survivors_inside == 1 and stats.survivors_outside == 1
		and stats.zombies_inside == 1 and stats.zombies_outside == 1 and stats.seeking == 1
		and stats.dormant == 1 and stats.downed == 1 and stats.revivifying == 1
		and stats.zombie_pressure == 1, "Seven disjoint populations, hostile pressure excludes seekers")
	_check(stats.buildings == 2 and stats.resources == 1 and stats.occupied_shelters == 1
		and stats.ruins == 1 and stats.barricaded == 1 and stats.barricade_strength == 9
		and stats.powered_labs == 1 and stats.powered == 1 and stats.revive_points == 1
		and stats.revival_capacity == 1 and stats.technicians == 1, "Infrastructure and usable stock from real sites and people")
	s.advance(1)
	s.set_graffiti(s.block_at(9, 4), "", true)
	s.set_barricade_strength(lab, 0)
	_check(s._try(medic, "revive", 3), "Individual revival is legal")
	stats = index.statistics(s, 0)
	_check(stats.powered == 0 and stats.generators == 1 and stats.barricaded == 0
		and stats.revive_points == 0 and stats.revival_capacity == 0 and stats.revivifying == 2
		and stats.zombie_pressure == 0, "Power expiry, consumables and transitions reflected before the next assessment")


func _migration() -> void:
	for requested in [30, 120, 240]:
		var s := _grid(0, 6)
		var target := _building(s, 14, 5)
		s.strategic.interval_minutes = requested
		var period := clampi(requested, 60, 180)
		var first := (480 / period + 1) * period
		var z: Dictionary = s.actors[1]
		s.actors[2].zombie_skills = ["lurching_gait"]
		s.actors[3].busy_until = first + 1
		s.actors[4].ap = -30
		s.actors[5].down = true
		s.actors[5].dormant = true
		s.actors[5].hp = 0
		s.actors[6].down = true
		s.actors[6].ready_at = first + 30
		s.actors[6].hp = 0
		_begin(s)
		s.advance_steps((first - 480) * 10 - 1)
		_check(s.strategic.interval_minutes == period and s.strategic.rounds == 0 and s.trace.is_empty(),
			"No work before the configured suburb deadline")
		s.advance_steps(1)
		var index := s.strategic.index
		_check(s.strategic.migrations == 2 and s.commands == {"move":2} and z.x == 10
			and z.ap == 48 and s.actors[2].ap == 49 and z.busy_until == first + 1
			and z.route_goal == target.id and z.route.size() == 4, "Only eligible pack members cross, paying their own movement costs")
		_check(index.statistics(s, 0).departures == 2 and index.statistics(s, 1).arrivals == 2
			and index.statistics(s, 0).total == 4 and index.statistics(s, 1).total == 2
			and s.population_errors().is_empty(), "Migration balances across the edge")
		s.advance(period / 2 - 1)
		_check(z.x == 10 and s.trace.size() == 2, "No teleportation, extra moves or immediate activity on arrival")
		s.advance(1)
		_check(z.x == 11 and s.current_block(z).id != target.id and not s.illegal and s.turns == 0,
			"The next suburb continues the route one paid hop at a time")
		s.retain_simulation_detail(s.current_block(z).id, 20)
		_check(s.npc_schedule.due_step(z.id) >= s.clock_step + 10 and is_same(z, s.actors[1]),
			"Promotion preserves identity and waits for travel recovery")


func _knowledge() -> void:
	var traces := []
	for x in [13, 19]:
		var s := _grid(1, 1)
		s.actors[1].x = x
		s.actors[1].inside = true
		s.actors[1].busy_until = 1440
		s.player().x = 32 - x
		for site in [13, 19]: _building(s, site, 5)
		_begin(s)
		s.advance(120)
		traces.append([s.trace, s.actors[2].route_goal])
	_check(traces[0] == traces[1], "Neither hidden occupancy nor the distant player's location guides hunters")
	var s := _grid(0, 1)
	var z: Dictionary = s.actors[1]
	z.memory = s.block_at(6, 5).id
	z.memory_until = 610
	z.npc_signal = "groan"
	_building(s, 14, 5)
	_begin(s)
	s.advance(120)
	_check(z.x == 8 and z.route_goal == z.memory, "A live heard lead outranks exploration")
	s.advance(120)
	_check(z.x == 9 and z.route_goal != z.memory, "An expired call does not steer the next assessment")
	s = _grid(0, 1)
	var lit := _building(s, 8, 5)
	lit.generator = true
	lit.fuel_until = 1000
	lit.doors = true
	_building(s, 14, 5)
	_begin(s)
	s.advance(120)
	_check(s.current_block(s.actors[1]) == lit, "Nearby light is a plausible attraction")
	s.advance(120)
	_check(not s.actors[1].inside and s.actors[1].x == 9 and s.actors[1].avoid_site == lit.id,
		"Locked doors without Memories exhaust an opportunity")
	s = _grid(1, 2)
	s.actors[2].zombie_skills = ["feeding_groan"]
	s.actors[3].x = 11
	s.actors[1].busy_until = 900
	s.actors[3].busy_until = 605
	_begin(s)
	s.advance(120)
	_check(s.commands.has("groan") and s.actors[3].memory == s.current_block(s.actors[2]).id
		and s.npc_in_detail(s.actors[3]) and s.npc_schedule.due_step(3) >= 6050,
		"Local call promotes real listeners across the border without bypassing cooldowns")


func _survivors() -> void:
	var s := _grid(1, 0)
	var a: Dictionary = s.actors[1]
	var refuge := _building(s, 12, 5)
	_begin(s)
	s.advance(120)
	_check(a.x == 10 and a.route_goal == refuge.id and a.ap == 49
		and s.strategic.migrations == 1, "A solitary survivor sets out for a public resource building")
	s.advance(24 * 60)
	_check(a.inside and s.current_block(a).id == refuge.id and refuge.doors
		and s.actors.size() == 2 and s.population_errors().is_empty(), "An isolated survivor secures a real shelter without spawning help")
	s = _grid(1, 1)
	var dangerous := _building(s, 8, 5)
	var safe := _building(s, 10, 5)
	s.actors[2].x = dangerous.x
	s.actors[2].busy_until = 900
	_begin(s)
	s.advance(120)
	_check(s.current_block(s.actors[1]).id == safe.id, "Visible danger disqualifies a closer shelter candidate")
	s = _grid(1, 0)
	var hospital := _building(s, 9, 5)
	hospital.doors = true
	a = s.actors[1]
	a.job = "Doctor"
	a.inside = true
	_begin(s)
	s.advance(120)
	_check(s.commands.has("search") and a.ap == 49 and a.supply_kind == "first_aid_kit"
		and s.npc_planner.memory.knows(a.id, hospital.id), "A medic searches a known resource site with the normal transaction")
	s = _grid(1, 1)
	a = s.actors[1]
	a.human_skills = ["necro_employment", "lab_experience"]
	s.give_item(a, "dna_extractor")
	s.give_item(a, "syringe")
	var seeker: Dictionary = s.actors[2]
	seeker.x = 10
	seeker.wants_revive = true
	seeker.human_skills = ["construction"]
	var marker := s.current_block(seeker)
	s.set_graffiti(marker, "Revive point", true)
	_begin(s)
	s.advance(120)
	_check(a.x == 10 and a.npc_known_markers.has(marker.id) and s.metrics.revivals == 0,
		"A technician goes to a visible patient across the border before providing care")
	s.advance(63)
	_check(s.commands.has("extract") and s.metrics.revivals == 1 and seeker.human and seeker.down
		and s.item_kind(a, "syringe").is_empty() and not s.illegal, "DNA evidence, one syringe and delayed revival")


func _reconciliation() -> void:
	var s := _grid(1, 0)
	var b := _building(s, 9, 5, "bank")
	b.ruin = 3
	b.ransack_hits = 5
	b.ruined_at = -2300
	var a: Dictionary = s.actors[1]
	a.inside = true
	a.human_skills = ["construction"]
	for kind in ["toolbox", "portable_generator", "fuel_can"]: s.give_item(a, kind)
	for site in s.blocks: s.ensure_descriptions(site)
	_begin(s)
	var rng: int = s.rng.state
	s.advance_steps(1207)
	var work := s.strategic.save_work()
	_check(b.ruin == 3 and b.generator and not s.powered(b) and a.ap == 49 and work == [[b.id, 6030]]
		and s.rng.state == rng and s.turns == 0, "Dark bank needs power before repair, future work scheduled separately")
	var loaded := Fixture.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i.ZERO)
	if not _check(s.save_to(SAVE) == OK and loaded.load_from(SAVE).is_empty()
			and loaded.strategic.save_work() == work, "Mid-round save restores future work"): return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var fallback := Sim.new()
	fallback.configure_simulation_levels(Levels.Mode.LEGACY)
	_check(fallback.load_from(SAVE).is_empty() and fallback.strategic.save_work().is_empty()
		and fallback.npc_schedule.due_step(1) > s.clock_step, "LEGACY resumes real actors without deferred work")
	s.trace.clear()
	s.advance_steps(120)
	for steps in [22, 1, 15, 82]: loaded.advance_steps(steps)
	_check(s.trace == loaded.trace and s.powered(b) and b.ruin == 0 and s.trace[1][8] == 3 and s.barricade_strength(b) > 0
		and s.actors == loaded.actors and s.blocks == loaded.blocks and s.rng.state == rng
		and s.strategic.save_work() == loaded.strategic.save_work(), "Chunking and reload preserve structures, supplies and rolls")
	s.retain_simulation_detail(b.id, 60)
	_check(s.materialize_encounter(b.id) == [1] and s.strategic.save_work().is_empty()
		and s.powered(s.current_block(a)) and b.last_simulated_step == s.clock_step
		and is_same(s.current_block(a), b), "Observable state is current on promotion and no round can be replayed")
	var old := loaded.player()
	for malformed in [null, [[b.id, 6000]], [[b.id, 6021]], [[b.id, 6040]], [[b.id, 6030], [b.id, 6030]], [[200, 6030]]]:
		data.strategic_work = malformed
		_write(data)
		_check(not loaded.load_from(COPY).is_empty() and is_same(old, loaded.player()), "Reject bad work before replacing live state")
	data.version = 7
	data.erase("strategic_work")
	_write(data)
	_check(loaded.load_from(COPY).is_empty() and loaded.strategic.save_work().is_empty()
		and loaded.actors[1].ap == 49 and loaded.blocks[b.id].ruin == 3, "v7 starts with no invented strategic follow-ups")
	loaded.advance(10)
	_check(loaded.blocks[b.id].generator and not loaded.powered(loaded.blocks[b.id]), "No retroactive assessments on migration")


func _write(data: Dictionary) -> void:
	var file := FileAccess.open(COPY, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()


func _boundaries() -> void:
	var s := _grid(1, 0)
	s.player().x = 11
	s.player().y = 5
	var door := _building(s, 10, 5)
	s.rebuild_geography_index()
	s.begin(true, Vector3i(0, 0, 1))
	var a: Dictionary = s.actors[1]
	s.advance(120)
	_check(a.x == 10 and not a.inside and a.ap == 49 and s.strategic.migrations == 1
		and s.neighbourhood.actions == 0 and s.npc_schedule.due_step(a.id) == -1,
		"A strategic arrival cannot also enter on a simultaneous neighbourhood round")
	s.advance(15)
	_check(a.inside and s.current_block(a).id == door.id and s.neighbourhood.actions == 1
		and s.suburb_statistics(door.id).occupied_shelters == 1, "The neighbourhood owns the next action and its census")
	s = _grid(1, 0)
	s.player().x = 11
	s.player().y = 5
	var shelter := _building(s, 9, 5)
	s.actors[1].inside = true
	s.actors[1].human_skills = ["construction"]
	s.rebuild_geography_index()
	s.begin(true, Vector3i(0, 0, 1))
	s.advance(120)
	var count: int = s.strategic.actions
	_check(not s.strategic.save_work().is_empty() and s.act("move", -1, {"dx":-1, "dy":0}).ok
		and s.simulation_levels.level_at(shelter.id) == Levels.Level.NEIGHBOURHOOD
		and s.strategic.save_work().is_empty(), "Moving the ring cancels a strategic follow-up without promoting to ACTIVE")
	s.advance(4)
	_check(s.strategic.actions == count and s.neighbourhood.actions == 0,
		"Changing levels preserves the completed work without running the old deadline")
	s = _grid(0, 1)
	s.actors[1].x = 6
	_building(s, 14, 5)
	_begin(s)
	s.advance(120)
	var z: Dictionary = s.actors[1]
	var loaded := Fixture.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i.ZERO)
	if not _check(z.x == 7 and z.route.size() == 7 and s.save_to(SAVE) == OK
			and loaded.load_from(SAVE).is_empty(), "Save an unfinished migration before the first crossing"): return
	s.trace.clear()
	s.advance(480)
	loaded.advance_steps(1757)
	loaded.advance_steps(3043)
	_check(z.x == 11 and s.trace == loaded.trace and s.actors == loaded.actors
		and s.strategic.migrations == 1 and loaded.strategic.migrations == 1
		and loaded.population_errors().is_empty(), "An unfinished route crosses once on the same steps after reload")
	s.configure_simulation_levels(Levels.Mode.LEGACY)
	_check(s.suburb_statistics(0).is_empty() and s.strategic.index.regions.is_empty()
		and s.npc_schedule.due_step(z.id) > s.clock_step, "Live fallback clears strategic state and restores tickets")


func _weeks() -> void:
	var s := Fixture.new()
	s.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i(0, 0, 2))
	if not _check(s.start(113, "Private", {"mode":"random", "width":23, "height":13,
			"counts":{"hospital":6, "necrotech_lab":2, "warehouse":8, "office":23},
			"malls":0, "forts":0, "zoos":0, "survivors":18, "zombies":32}).is_empty(),
			"Long absence fixture starts"): return
	var roster := s.actors.duplicate()
	var ids := []
	for a in roster: ids.append([a.first, a.last, a.job, a.original_human])
	var dormant: int = s.population_registry.counts().dormant
	s.advance(959)
	_check(dormant > 0 and s.population_registry.counts().dormant == dormant,
		"Strategic work leaves dormant bodies down before midnight")
	s.advance(481)
	for day in 21:
		if day > 0: s.advance(1440)
		var index := s.strategic.index
		var total := 0
		var net := 0
		var exact := true
		for id in index.regions.size():
			var stats := index.statistics(s, id)
			total += stats.total
			net += stats.arrivals - stats.departures
		for a: Dictionary in roster:
			exact = exact and is_same(s.actors[a.id], a) and ids[a.id] == [a.first, a.last, a.job, a.original_human]
			if a.id == 0: continue
			var site: int = s.current_block(a).id
			exact = exact and index.regions[index.by_site[site]].occupied.has(site)
			var ticket: int = s.npc_schedule.due_step(a.id)
			if s.npc_in_detail(a) and not a.dormant: exact = exact and ticket > s.clock_step
			else: exact = exact and ticket == -1
		_check(total == 50 and net == 0 and exact and not s.illegal and s.population_errors().is_empty(),
			"Daily identity, membership, ticket, AP, cooldown and migration audit, day %d" % (day + 1))
	_check(s.strategic.migrations > 0 and s.population_registry.counts().dormant < dormant,
		"Migration and seeded stirring continue across three weeks")
	var edge: Dictionary = s.blocks.back()
	s.retain_simulation_detail(edge.id, 20)
	_check(s.materialize_encounter(edge.id) == s.population_registry.block_ids(edge.id)
		and edge.last_simulated_step == s.clock_step and s.actors.size() == 51,
		"Returning to a partial edge suburb settles exactly the conserved residents")
	print("21 days, strategic actions ", s.strategic.actions, ", migrations ", s.strategic.migrations,
		", census ", s.population_registry.counts(), ", world events ", s.metrics)
