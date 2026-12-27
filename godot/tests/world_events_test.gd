extends SceneTree

const Fixture = preload("res://tests/neighbourhood_fixture.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Event = preload("res://scripts/world_event.gd")
const SITE := Fixture.SITE
const SAVE := "user://event-stage.json"
const COPY := "user://event-copy.json"

var checks := 0
var failures := 0


func _initialize() -> void:
	_roaming()
	_crossing()
	_calls()
	_overlapping_calls()
	_sieges()
	_survivors()
	_evacuation()
	_interruption()
	_aid()
	_lost_equipment()
	_persistence()
	print("World events: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok


func _city(jobs: Array, count: int, kind: String) -> Fixture:
	var s := Fixture.new()
	s.setup(41, jobs, count, kind)
	for a: Dictionary in s.actors:
		a.next_think = 481.0
		a.next_trip = 5000
	return s


func _building(s: Fixture, x: int, kind: String) -> Dictionary:
	var b := s.block_at(x, 5)
	b.type = kind
	s.initialize_block(b)
	b.doors = s.has_doors(b)
	return b


func _start(s: Fixture) -> void:
	s.rebuild_geography_index()
	s.begin(true, Vector3i.ZERO)


func _audit(s: Fixture, size: int) -> void:
	var seen := {}
	var unique := true
	for e in s.world_events.events.values():
		for id in e.participants:
			unique = unique and not seen.has(id) and s.world_events.event_for(id) == e
			seen[id] = true
	_check(unique and s.actors.size() == size + 1 and s.population_registry.counts().total == size
		and s.population_errors().is_empty(), "Population, event membership and locations agree")
	_check(not s.illegal, "All participants paid the actual cost and respected recovery")


func _roaming() -> void:
	var s := _city([], 9, "street")
	_building(s, 14, "hospital")
	var roster := s.actors.duplicate()
	s.actors[2].zombie_skills.append("lurching_gait")
	s.actors[4].down = true
	s.actors[4].dormant = true
	s.actors[5].wants_revive = true
	s.actors[6].busy_until = 700
	s.actors[7].ap = -12
	s.actors[8].down = true
	s.actors[8].ready_at = 700
	s.actors[9].down = true
	s.actors[9].human = true
	s.actors[9].ready_at = 700
	_start(s)
	var rng: int = s.rng.state
	s.advance(120)
	var e := s.world_events.event_for(1)
	if not _check(e != null and e.type == Event.HORDE and e.participants == [1, 2, 3],
		"Only available standing hunters form the roaming pack"): return
	_check(e.start_step == 6000 and e.next_step == 6150 and e.phase == "travelling" and e.minimum == 2,
		"Absolute deadlines and termination conditions")
	_check(s.actors[1].ap == 48 and s.actors[2].ap == 49 and s.turns == 0, "Each member pays its own movement AP")
	for id in e.participants:
		_check(s.current_block(s.actors[id]).id == e.location and s.actors[id].route_goal == e.objective,
			"Same hop and goal for the whole pack")
	var here := e.location
	s.advance_steps(149)
	_check(e.location == here, "No unsolicited travel before the next event assessment")
	s.advance_steps(1)
	_check(s.scent_distance(s.blocks[here], s.blocks[e.location]) == 1 and s.rng.state == rng
		and s.turns == 0 and s.world_events.sequence == 1, "A second collective hop without a utility turn or second assignment")
	for id in roster.size(): _check(is_same(roster[id], s.actors[id]), "No replacements")
	s.die(s.actors[1])
	_check(e.participants == [2, 3] and s.world_events.event_for(1) == null and e.history.back()[4] == "downed",
		"Loss removes only the fallen actor and transfers the anchor")
	s.die(s.actors[2])
	_check(s.world_events.events.is_empty() and s.world_events.event_for(3) == null, "A broken group releases even the last survivor")
	_audit(s, 9)


func _calls() -> void:
	for signal_name in ["groan", "bellow"]:
		var s := _city(["Consumer"], 7, "street")
		var caller: Dictionary = s.actors[2]
		caller.zombie_skills = ["feeding_groan", "bellow"]
		caller.x = 2
		s.actors[1].x = 2
		s.actors[1].busy_until = 650
		s.actors[3].x = 8
		s.actors[4].x = 12
		s.actors[5].x = 13
		s.actors[6].wants_revive = true
		s.actors[7].down = true
		s.actors[7].dormant = true
		s.actors[8].ap = 0
		_start(s)
		_check(s._try(caller, signal_name), "Real call with reachable prey")
		var e := s.world_events.event_for(3)
		var expected := [3, 4] if signal_name == "bellow" else [3]
		if not _check(e != null and e.type == Event.CONVERGENCE and e.history[0][4] == signal_name
				and e.participants == expected and e.objective == s.current_block(caller).id,
				"Only eligible receivers in the original hearing radius respond"): continue
		_check(s.npc_in_detail(s.actors[3]) and e.phase == "detailed" and s.actors[3].memory == e.objective
			and s.actors[5].memory == -1 and e.expires_step == 5700, "Original wake and hearing rules retained")
		s.advance(1)
		_check(s.turns > 0 and s.actors[3].x < 8, "Detailed pursuit follows the actual call")
		s.advance(89)
		_check(not s.world_events.events.has(e.id), "A call cannot outlive its lead")
		_audit(s, 8)


func _crossing() -> void:
	var s := _city([], 5, "street")
	_building(s, 14, "hospital")
	for b in s.blocks: s.ensure_descriptions(b)
	_start(s)
	for b in s.npc_local_sites(s.actors[1]):
		if b.id != SITE: s.retain_simulation_detail(b.id, 1230)
	s.advance(120)
	var e := s.world_events.event_for(1)
	if not _check(e != null and e.phase == "detailed" and s.turns == 0 and e.location != SITE,
			"Group walks into an active block without a second dispatch"): return
	_check(s.materialize_encounter(e.location) == [1, 2, 3, 4, 5] and s.materialize_encounter(e.location) == e.participants,
		"Repeated materialization returns the exact incoming group")
	for id in e.participants:
		_check(s.npc_schedule.due_step(id) == 6010 and s.actors[id].ap == 48, "One post-move ticket per member")
	var loaded := Fixture.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i.ZERO)
	if not _check(s.save_to(SAVE) == OK and loaded.load_from(SAVE).is_empty()
		and loaded.world_events.data() == s.world_events.data(), "Save in the middle of a detailed event"): return
	s.trace.clear()
	s.advance(60)
	loaded.advance_steps(27)
	loaded.advance_steps(573)
	_check(s.turns >= 5 and s.trace == loaded.trace and s.actors == loaded.actors and s.blocks == loaded.blocks
		and s.world_events.data() == loaded.world_events.data(), "Detailed turns, departure, event continuation and effects survive reload")
	_audit(loaded, 5)


func _overlapping_calls() -> void:
	var s := _city(["Consumer", "Consumer"], 4, "street")
	s.actors[1].x = 4
	s.actors[3].x = 4
	s.actors[3].zombie_skills = ["feeding_groan"]
	s.actors[4].zombie_skills = ["bellow"]
	_start(s)
	s.advance_steps(3)
	_check(s._try(s.actors[3], "groan"), "First signal arrives between whole minutes")
	var first := s.world_events.event_for(5)
	if not _check(first != null and first.participants == [4, 5, 6], "A real second caller can also be a listener"): return
	_check(s._try(s.actors[4], "bellow"), "Second caller has its own prey")
	var newer := s.world_events.event_for(5)
	if not _check(newer != null and newer.id > first.id and newer.objective == SITE and newer.participants == [3, 5, 6]
			and first.participants == [4], "A newer lead transfers listeners once, without duplicating their IDs"): return
	_audit(s, 6)
	var loaded := Fixture.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i.ZERO)
	_check(s.save_to(SAVE) == OK and loaded.load_from(SAVE).is_empty()
		and s.world_events.data() == loaded.world_events.data(), "Both overlapping assignments and fractional-minute starts reload")
	_check(loaded.start(23).is_empty() and loaded.world_events.events.is_empty() and loaded.world_events.sequence == 0,
		"A new city cannot inherit an old assignment or deadline")


func _sieges() -> void:
	var s := _city([], 5, "office")
	var b: Dictionary = s.blocks[SITE]
	s.set_barricade_strength(b, 4)
	_start(s)
	s.advance(120)
	var e := s.world_events.event_for(1)
	if not _check(e != null and e.type == Event.SIEGE and s.commands.has("break"), "Ordinary siege pounds a real wall"): return
	s.advance(100)
	_check(b.ruin == 3 and s.commands.get("ransack") == 5 and s.world_events.started.has(Event.DISPERSE)
		and not s.world_events.events.has(e.id) and s.turns == 0, "Breach, ruin and dispersal through inactive work")
	_audit(s, 5)
	s = _city([], 4, "mall")
	b = s.blocks[SITE]
	var other := _building(s, 9, "mall")
	b.complex = "East Mall"
	other.complex = "East Mall"
	var unrelated := _building(s, 7, "mall")
	unrelated.complex = "West Mall"
	for z in s.actors.slice(1): z.inside = true
	_start(s)
	s.advance(120)
	e = s.world_events.event_for(1)
	if not _check(e != null and e.type == Event.MALL and e.objective == SITE, "Occupied mall section under siege"): return
	var original := e.id
	s.advance(6)
	_check(e.id == original and b.ruin == 3 and e.objective == other.id and s.commands.has("move"),
		"The same siege advances into the adjoining mall section")
	s.advance(100)
	_check(other.ruin == 3 and unrelated.ruin == 0 and s.world_events.started.has(Event.DISPERSE),
		"Two independently ruined sections, no spill into the neighbouring complex")
	_audit(s, 4)
	s = _city([], 3, "office")
	b = s.blocks[SITE]
	b.generator = true
	b.fuel_until = 1500
	for z in s.actors.slice(1): z.zombie_skills.clear()
	_start(s)
	s.advance(135)
	_check(b.doors and b.ruin == 0 and not s.commands.has("enter") and s.world_events.started.has(Event.DISPERSE),
		"No predetermined breach without Memories of Life")
	_audit(s, 3)


func _survivors() -> void:
	for kind in ["hospital", "necrotech_lab", "office"]:
		var s := _city(["Volunteer", "Consumer"], 0, "street")
		var b := _building(s, 9, kind)
		b.ruin = 3
		b.ruined_at = s.minute - 2 * 1440
		b.ransack_hits = 5
		var builder: Dictionary = s.actors[1]
		if kind == "office": builder.human_skills.erase("necro_employment")
		if kind == "office": b.type = "necrotech_lab"
		s.give_item(s.actors[2], "portable_generator")
		s.give_item(s.actors[2], "fuel_can")
		_start(s)
		s.advance(120)
		var e := s.world_events.event_for(1)
		var expected := Event.LAB if kind == "necrotech_lab" else Event.RECLAIM
		if not _check(e != null and e.type == expected and e.objective == b.id and e.participants == [1, 2],
				"Repair party uses visible damage and respects lab disguise"): continue
		_check(s.current_block(builder) == b and s.current_block(s.actors[2]) == b and b.ruin == 3,
			"Trip precedes entry and work")
		s.advance(150)
		_check(b.ruin == 0 and s.powered(b) and s.commands.has("repair") and s.commands.has("fuel")
			and s.item_kind(s.actors[2], "portable_generator").is_empty() and s.turns == 0,
			"Real builder and generator carrier restore the destination")
		_check(e.type == Event.SHELTER and s.barricade_strength(b) > 0, "Reclamation becomes safehouse maintenance")
		_audit(s, 2)
	var s := _city(["NecroTech Lab Assistant", "Consumer"], 1, "necrotech_lab")
	var tech: Dictionary = s.actors[1]
	tech.human_skills.append("lab_experience")
	s.give_item(tech, "syringe")
	var patient: Dictionary = s.actors[3]
	patient.x = 9
	patient.wants_revive = true
	patient.human_skills = ["construction"]
	var marker := s.current_block(patient)
	s.set_graffiti(marker, "Revive point", true)
	_start(s)
	s.advance(120)
	var e := s.world_events.event_for(1)
	if not _check(e != null and e.type == Event.REVIVE and e.objective == marker.id and e.participants == [1, 2],
			"Revive team responds to observed patients without recruiting the patient"): return
	s.advance(45)
	_check(s.commands.get("extract") == 1 and s.metrics.revivals == 1 and patient.human
		and s.item_kind(tech, "syringe").is_empty() and not s.world_events.events.has(e.id),
		"Real DNA evidence, syringe, patient and end of service")
	_audit(s, 3)


func _evacuation() -> void:
	var s := _city(["Consumer", "Consumer"], 6, "office")
	var refuge := _building(s, 9, "hospital")
	for z in s.actors.slice(3):
		z.inside = true
		z.busy_until = 720
	_start(s)
	s.advance(120)
	var e := s.world_events.event_for(1)
	if not _check(e != null and e.type == Event.MIGRATE and e.objective == refuge.id,
		"Outnumbered survivors evacuate toward one observed refuge"): return
	s.advance(60)
	_check(s.actors[1].home == refuge.id and s.actors[2].home == refuge.id and s.commands.has("enter"),
		"Survivors leave, walk and enter before adopting a new shelter")
	_audit(s, 8)


func _interruption() -> void:
	var s := _city([], 4, "hospital")
	var b: Dictionary = s.blocks[SITE]
	s.set_barricade_strength(b, 20)
	_building(s, 7, "office")
	var p := s.player()
	p.x = 7
	p.y = 5
	p.inside = true
	p.human_skills.append("lab_experience")
	s.give_item(p, "syringe")
	_start(s)
	s.advance(120)
	var e := s.world_events.event_for(1)
	if not _check(e != null and s.turns == 0 and s.act("move", -1, {"dx":1,"dy":0,"free_run":false}).ok,
			"Player walks into a remote siege"): return
	_check(e.phase == "detailed" and s.materialize_encounter(SITE) == [1, 2, 3, 4]
		and s.strategic.save_work().is_empty(), "Only the actual participants appear and pending collective work stops")
	for id in e.participants:
		_check(s.npc_schedule.due_step(id) > s.clock_step and not s.actors[id].inside, "Recovered individual ticket at the actual entrance")
	s.advance(1)
	var z: Dictionary = s.actors[1]
	z.prefers_undead = false
	_check(s.turns > 0 and s.act("revive", 1).ok and z.human and z.down and not e.participants.has(1)
		and s.item_kind(p, "syringe").is_empty(), "Player interrupts the attack by injecting a real participant")
	s.advance(2)
	for i in 4:
		_check(s.act("move", -1, {"dx":-1,"dy":0}).ok, "Player walks out of sight")
		s.advance(1)
	# A pursuer can continue fighting the revived survivor after the player
	# is out of sight. Let the resulting combat detail requests expire.
	s.advance(19)
	_check(e.phase == "detailed" and not s.npc_in_detail(s.actors[2]) and s.npc_in_detail(s.actors[4])
		and s.current_block(s.actors[4]).id != SITE, "A pursuer keeps its own fight and position after the siege block demotes")
	s.advance(45)
	_check(e.phase != "detailed" and e.history.any(func(h): return h[4] == "revived")
		and e.history.any(func(h): return h[4] == "resumed") and is_same(z, s.actors[1])
		and s.world_events.event_for(1) == null, "Loss reconciled after departure and retention")
	var wall := s.barricade_strength(b)
	s.advance(31)
	_check(s.metrics.revivals == 1 and is_same(b, s.blocks[SITE]) and s.barricade_strength(b) <= wall
		and s.population_registry.counts().total == 4,
		"Resumption cannot replay the injection, restore a wall or fabricate replacements")
	_audit(s, 4)


func _aid() -> void:
	var s := _city(["Volunteer", "Consumer"], 0, "hospital")
	var b: Dictionary = s.blocks[SITE]
	_building(s, 7, "office")
	var p := s.player()
	p.x = 7
	p.y = 5
	p.inside = true
	p.human_skills.append("free_running")
	s.give_item(p, "first_aid_kit")
	s.give_item(p, "portable_generator")
	s.give_item(p, "radio")
	var uid: int = s.item_kind(p, "radio").uid
	var worker: Dictionary = s.actors[1]
	worker.hp = 23
	_start(s)
	s.advance(120)
	var e := s.world_events.event_for(1)
	if not _check(e != null and e.type == Event.SHELTER and s.act("move", -1, {"dx":1,"dy":0}).ok,
			"Enter a safehouse being established"): return
	s.advance(1)
	_check(s.act("heal", 1).ok and worker.hp > 23, "Player aid changes persistent injuries")
	s.advance(1)
	_check(s.act("give", 1, {"uid":uid}).ok, "Give supplies to a participant")
	var healed: int = worker.hp
	s.advance(1)
	_check(s.act("generator").ok, "Player installs a generator while the group is in detail")
	s.advance(1)
	_check(s.act("move", -1, {"dx":-1,"dy":0}).ok, "Leave by the roof")
	s.advance(30)
	_check(worker.hp == healed and not s.item_by_uid(worker, uid).is_empty() and s.item_by_uid(p, uid).is_empty()
		and e.phase != "detailed" and b.generator and s.item_kind(p, "portable_generator").is_empty()
		and s.barricade_strength(b) > 0, "Resumed shelter work preserves aid, item identity, generator and the real wall")
	_audit(s, 2)


func _lost_equipment() -> void:
	var s := _city(["Volunteer", "Consumer"], 0, "street")
	var b := _building(s, 9, "hospital")
	b.ruin = 3
	b.ransack_hits = 5
	b.ruined_at = s.minute
	var worker: Dictionary = s.actors[1]
	var tool := s.item_kind(worker, "toolbox")
	_start(s)
	s.advance(121)
	var e := s.world_events.event_for(1)
	if not _check(e != null and e.type == Event.RECLAIM and e.location == b.id, "Equipped expedition reaches the ruin"): return
	s.retain_simulation_detail(b.id, 1)
	_check(e.phase == "detailed" and s._try(worker, "drop", -1, {"uid":tool.uid}), "The builder loses their toolbox during detail")
	s.advance(100)
	_check(e.phase != "detailed" and b.ruin == 3 and not s.commands.has("repair")
		and s.item_kind(worker, "toolbox").is_empty(), "A lost tool can defeat the expedition after demotion")
	_audit(s, 2)


func _persistence() -> void:
	var s := _city([], 4, "street")
	_building(s, 14, "hospital")
	for b in s.blocks: s.ensure_descriptions(b)
	_start(s)
	s.advance_steps(1207)
	var loaded := Fixture.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i.ZERO)
	if not _check(s.world_events.events.size() == 1 and s.save_to(SAVE) == OK and loaded.load_from(SAVE).is_empty()
			and loaded.world_events.data() == s.world_events.data(), "Mid-trip v10 record and deadlines round trip"): return
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	s.trace.clear()
	s.advance_steps(9500)
	for n in [3, 91, 4766, 4640]: loaded.advance_steps(n)
	_check(s.trace == loaded.trace and s.actors == loaded.actors and s.blocks == loaded.blocks
		and s.world_events.data() == loaded.world_events.data() and s.rng.state == loaded.rng.state,
		"Same ordered outcomes across midnight and irregular reload chunks")
	_audit(loaded, 4)
	var before := loaded.player()
	for bad in [{"id":0}, {"type":"invented"}, {"location":0}, {"objective":256}, {"phase":"victory"},
			{"participants":[1, 1]}, {"participants":[0, 1]}, {"participants":[1, 8]}, {"participants":[1, 2.5]},
			{"start_step":6008}, {"next_step":6000}, {"expires_step":700000}, {"minimum":0}, {"history":[[]]}]:
		var invalid := saved.duplicate(true)
		invalid.world_events.events[0].merge(bad, true)
		_reject(loaded, before, invalid)
	var duplicate := saved.duplicate(true)
	duplicate.world_events.sequence = 2
	duplicate.world_events.events.append(duplicate.world_events.events[0].duplicate(true))
	duplicate.world_events.events[1].id = 2
	_reject(loaded, before, duplicate)
	for key in ["wants_revive", "human", "down", "dormant"]:
		var invalid := saved.duplicate(true)
		invalid.actors[1][key] = true
		_reject(loaded, before, invalid)
	var legacy := Fixture.new()
	legacy.configure_simulation_levels(Levels.Mode.LEGACY)
	_check(legacy.load_from(SAVE).is_empty() and legacy.world_events.events.is_empty()
		and legacy.npc_schedule.due_step(1) > legacy.clock_step, "LEGACY resumes utility turns with no event orders")
	saved.erase("world_events")
	_reject(loaded, before, saved)
	saved.version = 9
	_write(saved)
	_check(loaded.load_from(COPY).is_empty() and loaded.world_events.events.is_empty() and loaded.world_events.sequence == 0
		and loaded.actors[1].ap == 48, "v9 migration retains paid travel without inventing a group")
	loaded.last_commit.clear() # Discard fixture timestamps from the later save.
	loaded.advance(120)
	loaded.configure_simulation_levels(Levels.Mode.LEGACY)
	_check(loaded.world_events.events.is_empty() and loaded.npc_schedule.due_step(1) > loaded.clock_step, "Live fallback relinquishes membership")
	_audit(loaded, 4)


func _reject(s: Fixture, before: Dictionary, invalid: Dictionary) -> void:
	_write(invalid)
	_check(not s.load_from(COPY).is_empty() and is_same(before, s.player()), "Invalid event rejected atomically")


func _write(city: Dictionary) -> void:
	var file := FileAccess.open(COPY, FileAccess.WRITE)
	file.store_string(JSON.stringify(city, "", true, true))
	file.close()
