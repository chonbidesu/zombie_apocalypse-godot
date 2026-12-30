extends "res://tests/survivor_opportunities.gd"
## Real directed routes, DNA, spending, collective invitations and recovery.
const Service = preload("res://scripts/npc_utility/revival_expedition.gd")
const Event = preload("res://scripts/world_event.gd")
const Pool = preload("res://scripts/collective_actions.gd").Pool
const JOB := "NecroTech Lab Assistant"
const MARK := Fixture.SITE + 3
const SAVE := "user://b6-trip.json"
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	return ok


func _initialize() -> void:
	for schedule in ["LEGACY", "ACTIVE", "NEIGHBOURHOOD", "STRATEGIC"]:
		hidden(schedule)
		for condition in ["many", "last", "invalid", "rot", "stale", "reserve"]:
			queue(schedule, condition)
		continuation(schedule)
		recovery(schedule)
	for reason in ["graffiti", "attack", "absent", "lost", "exit", "expired", "death"]:
		interrupted(reason)
	gates()
	sightings()
	delayed_stand()
	transfers()
	ranking()
	events()
	laboratory()
	print("B6 revival expeditions %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func city(count := 1, doses := 1, jobs := [JOB]) -> Fixture:
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, jobs, count, "hospital")
	var a: Dictionary = s.actors[1]
	a.human_skills.append("lab_experience")
	a.prefers_undead = false
	a.next_think = 481.0
	a.next_trip = 9000
	for i in doses: s.give_item(a, "syringe")
	s.set_graffiti(s.blocks[MARK], "Revive point", true)
	a.npc_known_markers = [MARK]
	for z in s.actors.slice(jobs.size() + 1):
		z.x += 3
		z.next_think = 9000.0
		z.busy_until = 9000.0
		z.human_skills = ["construction"]
		z.wants_revive = true
	return s


func start(s: Fixture, schedule: String) -> void:
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])


func until(s: Fixture, command: String, count := 1) -> bool:
	for step in 1900:
		if s.commands.get(command, 0) >= count: return true
		s.advance_steps(1)
	return check(false, "Missing " + command + " " + str(s.trace.slice(0, 12)))


func hidden(schedule: String) -> void:
	var prefix := []
	for condition in ["empty", "waiting", "unknown"]:
		var s := city()
		var a: Dictionary = s.actors[1]
		var z: Dictionary = s.actors[2]
		if condition == "empty": z.x += 3
		z.wants_revive = condition == "waiting"
		start(s, schedule)
		if not until(s, "move", 3): continue
		if prefix.is_empty(): prefix = s.trace.duplicate(true)
		check(prefix == s.trace, schedule + " unseen population and private preference cannot change departure")
		check(not a.inside and s.current_block(a).id == MARK, schedule + " arrives on street")
		if not until(s, "enter"): continue
		check(a.inside and s.current_block(a).id == Fixture.SITE and not Service.active(a), schedule + " back inside")
		var expected := int(condition != "empty")
		check(s.metrics.revivals == expected and s.spent == 8 + expected * 2, schedule + " AP and injections")
		check(a.xp == expected * 14 and a.service_memory[str(MARK)].demand == expected, schedule + " observation and XP")
		check(not s.illegal and s.population_errors().is_empty(), schedule + " legal identity ledger")
		if not expected:
			s.advance(400)
			check(s.commands.get("leave") == 1, schedule + " no blind empty repeat")


func queue(schedule: String, condition: String) -> void:
	var s := city(3, 1 if condition == "last" else 3)
	var a: Dictionary = s.actors[1]
	var first: Dictionary = s.actors[2]
	var second: Dictionary = s.actors[3]
	var expected := 3
	match condition:
		"last": expected = 1
		"invalid":
			first.human_skills = []
			second.down = true
			expected = 1
		"rot":
			first.zombie_skills.append("brain_rot")
			expected = 2
		"stale":
			first.tagged_skills = ["construction"]
			first.tagged_until = s.minute
			first.human_skills = []
			second.tagged_skills = ["construction"]
			second.tagged_until = s.minute + 400
			expected = 2
		"reserve":
			# Exactly enough for one scan, one injection and a safe return.
			a.ap = 18
			expected = 1
	start(s, schedule)
	if not until(s, "enter"): return
	var label := schedule + "/" + condition
	if condition == "reserve":
		expected += int((s.trace[0][0] - 4800) / 600)
		check(a.ap >= 8, label + " reserve after re-entry")
	check(s.metrics.revivals == expected and a.inside, label + " queue " + str(s.trace))
	check(s.commands.get("extract", 0) == expected + int(condition == "invalid"), label + " scan count")
	check(not s.illegal and s.population_errors().is_empty(), label + " no illegal action")
	if condition in ["invalid", "stale", "rot"]: check(not first.human, label + " ineligible")
	if condition == "stale": check(s.trace[4][2] == "revive" and s.trace[4][3] == second.id, label + " prefer current profile")
	if condition == "last": check(s.item_kind(a, "syringe").is_empty(), label + " last syringe consumed")


func interrupted(reason: String) -> void:
	var s := city()
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	start(s, "STRATEGIC")
	if not until(s, "move", 1 if reason in ["graffiti", "expired", "death"] else 3): return
	match reason:
		"graffiti": s.set_graffiti(s.blocks[MARK], "closed", true)
		"attack":
			z.busy_until = s.now()
			check(s._try(z, "attack", a.id), "Real attack during service")
		"absent":
			if not until(s, "extract"): return
			z.x += 1
			s._relocate(z, MARK, MARK + 1)
		"lost": s.consume(a, s.item_kind(a, "syringe"))
		"exit":
			s.set_barricade_strength(s.blocks[Fixture.SITE], 21)
			s.blocks[Fixture.SITE + 1].type = "hospital"
			z.zombie_skills.append("brain_rot")
		"expired": a.ap_session.expires = s.clock_step + 31
		"death":
			s.die(a)
			check(not Service.active(a) and s.sessions.arrivals.due_step(a.id) < 0, "Death releases worker")
			return
	s.advance(48)
	check(not Service.active(a) and s.metrics.revivals == 0 and not s.illegal, reason + " abandoned " + str(s.trace))
	if reason != "expired": check(a.inside, reason + " withdrawal")
	if reason == "exit": check(s.current_block(a).id == Fixture.SITE + 1, "Changed entrance redirected")
	if reason == "graffiti": check(MARK not in a.npc_known_markers, "Local graffiti supersedes memory")


func gates() -> void:
	for reason in ["untrained", "scanner", "empty", "ap", "exit", "outbound", "return", "unknown", "fort"]:
		var s := city()
		var a: Dictionary = s.actors[1]
		start(s, "LEGACY")
		match reason:
			"untrained": a.human_skills.erase("lab_experience")
			"scanner": s.consume(a, s.item_kind(a, "dna_extractor"))
			"empty": s.consume(a, s.item_kind(a, "syringe"))
			"ap": a.ap = 17
			"exit": s.set_barricade_strength(s.current_block(a), 21)
			"unknown": a.npc_known_markers.clear()
			"fort": s.blocks[MARK].fort = "closed"
			"outbound", "return":
				for id in s.navigation.get_point_connections(MARK):
					if reason == "return": s.navigation.disconnect_points(MARK, id, false)
					else: s.navigation.disconnect_points(id, MARK, false)
		check(not Service.depart(s, a, s.current_block(a)) and s.trace.is_empty(), "Rejected " + reason)
		if reason in ["outbound", "return"]:
			var queries: int = s.route_cache.requests
			check(not Service.depart(s, a, s.current_block(a)) and s.route_cache.requests == queries, "Closed route remembered")


func sightings() -> void:
	var s := city()
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	a.x += 2
	a.inside = false
	z.x += 3
	start(s, "LEGACY")
	s.observe_npc_landmarks(a)
	var note: Dictionary = a.service_memory[str(MARK)]
	check(note.blocked and note.demand == 0 and note.at == -1, "Passing an empty site is not a visit")
	z.x -= 3
	s._relocate(z, MARK + 3, MARK)
	Service.observe(s, a, s.blocks[MARK])
	note = a.service_memory[str(MARK)]
	check(not note.blocked and note.demand == 1, "Fresh local evidence reopens a closed lead")
	var data := {"blocks":s.blocks, "actors":s.actors, "minute":s.minute}
	check(Service.valid(a.service_memory, data), "Valid observation")
	for key in ["seen", "risk", "demand", "blocked"]:
		var bad: Dictionary = a.service_memory.duplicate(true)
		bad[str(MARK)][key] = -2
		check(not Service.valid(bad, data), "Reject bad observation " + key)


func delayed_stand() -> void:
	var s := city()
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	a.inside = false
	a.x = z.x
	a.next_think = 9000
	z.ap = 8
	z.busy_until = s.now()
	z.original_human = true
	z.prefers_undead = false
	s.blocks[MARK].type = "hospital"
	s.initialize_block(s.blocks[MARK])
	s.rebuild_geography_index()
	start(s, "STRATEGIC")
	check(s._try(a, "revive", z.id), "Delayed patient injected")
	s.advance(29)
	check(z.down and z.ap == 8 and s.save_to(SAVE) == OK, "Resting before stand")
	var loaded := Fixture.new()
	loaded.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	loaded.configure_simulation_levels(Fixture.SimulationLevels.Mode.HYBRID, Vector3i.ZERO)
	if not check(loaded.load_from(SAVE).is_empty(), "Load waiting patient"): return
	for t in [s, loaded]:
		var p: Dictionary = t.actors[2]
		t.advance(30)
		check(p.down and p.ap == 9, "No early stand at nine AP")
		t.advance(1)
		check(p.human and not p.down and p.ap == 0, "Paid ten AP on the second refill")
		check(t.npc_is_offline(p) and p.recovery_mode == "exhausted_rest", "Normal exhaustion still applies")
		t.advance(700)
		check(p.human and p.inside and not t.illegal, "Seeks shelter after exhaustion")
	check(s.trace.slice(1) == loaded.trace, "Ordered recovery commands")
	check(s.actors == loaded.actors and s.rng.state == loaded.rng.state, "Restore stand deadline and recovery")


func transfers() -> void:
	var s := city()
	start(s, "STRATEGIC")
	if not until(s, "move"): return
	var a: Dictionary = s.actors[1]
	s.configure_simulation_levels(Fixture.SimulationLevels.Mode.HYBRID, SCHEDULES.ACTIVE)
	check(Service.active(a) and a.ap_session.due == 0, "Promotion retains job and cancels collective ticket")
	if not until(s, "extract"): return
	s.configure_simulation_levels(Fixture.SimulationLevels.Mode.HYBRID, Vector3i.ZERO)
	check(a.ap_session.due > s.clock_step, "Demotion requests continuation")
	s.advance(36)
	check(s.metrics.revivals == 1 and a.inside and not s.illegal, "One paid injection after handoff")
	s = city()
	start(s, "STRATEGIC")
	if not until(s, "leave"): return
	s.behaviour_policy = Fixture.BehaviourPolicy.ORIGINAL
	check(not Service.active(s.actors[1]) and s.sessions.arrivals.next_after(s.clock_step) == -1, "Fallback cancels tickets")


func ranking() -> void:
	var other := MARK + 1
	for condition in ["demand", "recent", "danger", "distance"]:
		var s := city(0, 3)
		var a: Dictionary = s.actors[1]
		s.set_graffiti(s.blocks[other], "Revive point", true)
		a.npc_known_markers.append(other)
		start(s, "LEGACY")
		if condition != "distance":
			Service._note(s, a, other, 3, 3 if condition == "danger" else 0, false)
			if condition != "recent": a.service_memory[str(other)].at -= 300
		check(Service.depart(s, a, s.current_block(a)) and a.ap_session.goal == (other if condition == "demand" else MARK), "Rank " + condition)


func events() -> void:
	var s := city(1, 1, [JOB, "Consumer"])
	start(s, "STRATEGIC")
	var a: Dictionary = s.actors[1]
	var ids: Array[int] = [1, 2]
	s.world_events._start(s, Event.SHELTER, ids, Fixture.SITE)
	check(not Service.depart(s, a, s.current_block(a)), "Assigned worker cannot depart")
	s.world_events.release(s, 1, "test")
	check(Service.depart(s, a, s.current_block(a)), "Released worker can depart")
	var outside := Pool.new()
	outside.available = [a, s.actors[2]]
	s.world_events.consider(s, s.current_block(a), outside, outside)
	check(s.world_events.event_for(1) == null and Service.active(a), "Active service excluded from recruitment")


func recovery(schedule: String) -> void:
	var s := city()
	var z: Dictionary = s.actors[2]
	z.original_human = true
	z.prefers_undead = false
	z.next_think = 481.0
	z.busy_until = 480.0
	z.memory = MARK + 3
	z.memory_until = 900
	z.npc_known_markers = [MARK, MARK + 3]
	s.blocks[MARK + 1].type = "hospital"
	start(s, schedule)
	if not until(s, "revive"): return
	check(z.human and z.down and s.current_block(z).id == MARK, schedule + " waits on marker")
	var due: int = z.ready_at * 10
	s.advance_steps(due - s.clock_step - 1)
	check(z.down, schedule + " stand not early")
	s.advance_steps(1)
	check(not z.down and z.human and z.ap == 40, schedule + " legal timely human stand")
	s.advance(10)
	check(z.inside and z.human and s.current_block(z).id == MARK + 1 and not s.illegal, schedule + " shelter after revival " + str(s.trace))


func laboratory() -> void:
	for condition in ["unpowered", "untrained", "legal"]:
		var s := city()
		var a: Dictionary = s.actors[1]
		var z: Dictionary = s.actors[2]
		var b := s.current_block(a)
		b.type = "necrotech_lab"
		b.generator = condition != "unpowered"
		b.fuel_until = 9000
		b.generator_hp = Fixture.C.GENERATOR_HP
		if condition != "untrained": a.human_skills.append("necronet")
		z.x = a.x
		z.inside = true
		z.zombie_skills.append("brain_rot")
		z.tagged_until = s.minute + 500
		z.tagged_skills = ["construction"]
		start(s, "LEGACY")
		check(not s._try(a, "extract", z.id), condition + " no Brain Rot scan")
		var legal: bool = condition == "legal"
		check(s._try(a, "revive", z.id) == legal and a.ap == (40 if legal else 50), condition + " powered lab gate and cost")
		check(s.item_kind(a, "syringe").is_empty() == legal and not s.illegal, condition + " real consumption")


func continuation(schedule: String) -> void:
	var s := city(2, 2)
	start(s, schedule)
	if not until(s, "extract"): return
	if not check(s.save_to(SAVE) == OK, "Save service"): return
	var t := Fixture.new()
	t.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	var modes := Fixture.SimulationLevels.Mode
	t.configure_simulation_levels(modes.LEGACY if schedule == "LEGACY" else modes.HYBRID, SCHEDULES[schedule])
	if not check(t.load_from(SAVE).is_empty(), "Load service"): return
	s.trace.clear()
	s.advance(50)
	t.deadline_aware = false
	t.advance(50)
	check(s.trace == t.trace and s.metrics.revivals == 2, schedule + " ordered continuation")
	check(s.actors == t.actors and s.rng.state == t.rng.state and not t.illegal, schedule + " fixed-step equality")
