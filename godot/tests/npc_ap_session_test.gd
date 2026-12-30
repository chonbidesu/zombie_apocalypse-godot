extends "res://tests/survivor_opportunities.gd"
## Real clocks, cooldowns, spatial membership and command ledger. Only the
## controlled missed-search case removes loot randomness.
const Sessions = Fixture.ApSessions
const Levels = Fixture.SimulationLevels
const SAVE := "user://b2-session.json"
var checks := 0
var failures := 0


class EmptyStore extends Fixture:
	func roll_search(_b: Dictionary, _a: Dictionary = {}, _store: String = "") -> String:
		return ""


func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok


func _initialize() -> void:
	for schedule in ["STRATEGIC", "NEIGHBOURHOOD"]:
		travel(schedule)
		for change in ["moved", "lost", "danger", "blocked", "death", "stale", "busy"]:
			interruption(schedule, change)
	for hybrid in [false, true]:
		reserve(hybrid)
		free_actions(hybrid)
	for tier in ["STRATEGIC", "NEIGHBOURHOOD", "ACTIVE", "LEGACY"]:
		continuation(tier)
	retries()
	long_trip()
	recovery()
	handoff()
	starvation()
	revival()
	invalid_save()
	mixed_city()
	print("B2 AP sessions %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func medical(schedule: String, revised := true) -> Fixture:
	var s := Fixture.new()
	if revised: s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, ["NecroTech Lab Assistant"], 1, "necrotech_lab")
	var a: Dictionary = s.actors[1]
	a.human_skills.append("lab_experience")
	s.give_item(a, "syringe")
	a.next_think = 481.0
	a.next_trip = 2000
	var z: Dictionary = s.actors[2]
	z.x += 1
	z.wants_revive = true
	z.human_skills = ["free_running"]
	z.next_think = 2000.0
	z.busy_until = 2000.0
	s.set_graffiti(s.current_block(z), "Revive point", true)
	s.set_barricade_strength(s.current_block(a), 10)
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	return s


func travel(schedule: String) -> void:
	var phase := 120 if schedule == "STRATEGIC" else 15
	for revised in [false, true]:
		var s := medical(schedule, revised)
		var a: Dictionary = s.actors[1]
		s.advance(phase + 3)
		check(a.last_action == "move" and not a.inside and a.ap == 48, schedule + " real departure and walk")
		check(s.sessions.arrivals.due_step(1) == (s.clock_step + 30 if revised else -1), "One pending destination turn")
		if revised:
			var plan: Dictionary = a.ap_session
			check(plan.primary == "field" and plan.secondary == "revive" and plan.target == 2, "Sample then treat")
			check(plan.start_ap == 50 and plan.action_ap == 1 and plan.safe_site == a.home and plan.return_ap == 2, "Street budget and cover")
		s.advance_steps(29)
		check(s.trace.size() == 2, "No work while travelling")
		s.advance_steps(31)
		check(s.metrics.revivals == int(revised) and s.turns == 0, schedule + " injection stays collective")
		if revised:
			check(s.spent == 4 and a.xp == 14 and s.item_kind(a, "syringe").is_empty(), "Paid treatment exactly once")
			s.advance(6)
			check(a.inside and s.current_block(a).id == a.home and not a.has("ap_session"), "Return to known shelter")
			check(s.sessions.arrivals.due_step(1) < 0 and s.sessions.workers <= Sessions.MAX_FOLLOWUPS, "Completed chain closed")
		check(not s.illegal and s.population_errors().is_empty(), "Legal actions, conserved people")


func interruption(schedule: String, change: String) -> void:
	var s := medical(schedule)
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	s.advance(123 if schedule == "STRATEGIC" else 18)
	match change:
		"moved":
			var before: int = s.current_block(z).id
			z.x += 1
			s._relocate(z, before, s.current_block(z).id)
		"lost": s.consume(a, s.item_kind(a, "dna_extractor"))
		"danger": a.infected = true
		"blocked": s.set_barricade_strength(s.blocks[a.home], 21)
		"death": s.die(a)
		"stale": a.ap_session.expires = s.clock_step + 1
		"busy": a.busy_until = s.now() + 7
	s.advance(3)
	check(not s.commands.has("extract") and s.metrics.revivals == 0, schedule + " invalidated " + change)
	if change == "death":
		check(a.down and not a.has("ap_session") and s.sessions.arrivals.due_step(a.id) < 0, "Death cancels ticket")
	elif change in ["busy", "stale"]:
		check(s.trace.size() == 2 and s.sessions.arrivals.due_step(a.id) < 0, "No debt replay")
	elif change != "blocked":
		check(a.last_action == "move" and s.current_block(a).id == a.home, "Withdraw after " + change)
	check(not s.illegal and s.population_errors().is_empty(), "Interrupted safely")


func supplies(hybrid: bool, jobs := 1) -> EmptyStore:
	var s := EmptyStore.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	var roles := []
	for id in jobs: roles.append("Consumer")
	s.setup(4815, roles, 0, "hospital")
	var goal: Dictionary = s.blocks[Fixture.SITE + 1]
	goal.type = "hospital"
	s.initialize_block(goal)
	goal.doors = true
	for a in s.actors:
		if not a.id: continue
		a.supply_kind = "first_aid_kit"
		a.supply_goal = goal.id
		a.next_think = 481.0
		a.next_trip = 2000
	s.begin(hybrid, Vector3i.ZERO)
	return s


func reserve(hybrid: bool) -> void:
	var s := supplies(hybrid)
	var a: Dictionary = s.actors[1]
	a.ap = 16
	if hybrid: a.ap -= 4 # Four normal refills before the first assessment.
	s.advance(120 if hybrid else 1)
	if not check(a.has("ap_session"), "Trip with partial AP " + str(s.trace)): return
	check(a.ap_session.start_ap == 16 and a.ap_session.return_ap == 3 and a.ap_session.emergency_ap == 9, "Reserve both legs")
	for step in 400:
		if a.inside and s.current_block(a).id == a.home: break
		s.advance_steps(1)
	check(s.trace.map(func(r): return r[2]) == ["leave","move","enter","search","leave","move","enter"], "Exactly one affordable attempt " + str(s.trace))
	check(a.ap == 9 and s.spent == 7 and not s.illegal, "Keep emergency AP after entry")
	check(not a.has("ap_session") and a.supply_goal < 0, "No stale return")
	var poor := supplies(hybrid)
	var worker: Dictionary = poor.actors[1]
	worker.ap = 15
	check(not poor.npc_planner.supplies.run_trip(poor, worker, poor.current_block(worker)) and worker.ap == 15, "Decline underfunded trip")


func retries() -> void:
	var s := supplies(true)
	var a: Dictionary = s.actors[1]
	s.advance(123)
	var destination := s.current_block(a)
	s.set_barricade_strength(destination, 21)
	s.advance(12)
	check(not s.commands.has("search") and a.inside and s.current_block(a).id == a.home, "Recheck blocked entrance")
	check(a.avoid_site == destination.id and a.avoid_until > s.minute, "Temporarily exclude failed destination")
	s = supplies(true)
	a = s.actors[1]
	s.advance(165)
	var attempts: int = s.commands.get("search", 0)
	check(attempts > 0 and attempts <= Sessions.MAX_SEARCHES, "Bound failed searches")
	check(s.sessions.workers <= Sessions.MAX_FOLLOWUPS and a.inside and s.current_block(a).id == a.home, "Leave time to get home")
	check(a.avoid_site == Fixture.SITE + 1 and a.avoid_until > s.minute and a.next_trip > 600, "Back off after misses")
	check(not s.illegal and s.turns == 0, "No detailed planning for distant supplies")


func long_trip() -> void:
	var s := supplies(true)
	var a: Dictionary = s.actors[1]
	var site: Dictionary = s.blocks[a.home + 5]
	site.type = "hospital"
	s.initialize_block(site)
	a.supply_goal = site.id
	s.advance(144)
	check(s.commands.get("search", 0) >= 1, "Use affordable opportunity across a suburb boundary " + str(s.trace))
	check(s.sessions.workers <= Sessions.MAX_FOLLOWUPS and s.turns == 0 and not s.illegal, "Crossing does not reset the allowance")


func free_actions(hybrid: bool) -> void:
	var s := supplies(hybrid)
	var a: Dictionary = s.actors[1]
	a.supply_goal = a.home
	a.scout_site = a.home
	a.scout_day = 0
	a.scout_used = 0
	s.advance(145 if hybrid else 18)
	var count: int = s.commands.get("search", 0)
	check(count == Sessions.MAX_FREE and a.ap == 50, "No infinite discounted search " + str(s.trace))
	check(s.sessions.arrivals.due_step(a.id) < 0 and not s.illegal, "Even free actions observe cooldown")


func starvation() -> void:
	var s := supplies(true, 12)
	# Keep a bystander at the destination ready after the phase snapshot.
	var other: Dictionary = s.actors[12]
	other.x += 1
	other.next_think = 605.0
	other.supply_goal = -1
	other.xp = 100
	s.reindex()
	s.advance(150)
	var seen := {}
	for r in s.trace:
		if r[2] == "search": seen[r[1]] = true
	check(seen.size() == 11 and not s.illegal, "Concurrent travellers all get a turn")
	check(other.npc_purchases == 0 and other.last_action == "", "No extra work for unrelated residents")
	s.advance(90)
	check(other.npc_purchases > 0, "No starvation of regular assessments")


func handoff() -> void:
	var s := medical("STRATEGIC")
	s.advance(123)
	var a: Dictionary = s.actors[1]
	var site: int = s.current_block(a).id
	var due := s.sessions.arrivals.due_step(a.id)
	s.configure_simulation_levels(Levels.Mode.HYBRID, Fixture.RADII)
	check(s.sessions.arrivals.due_step(a.id) == due, "Transfer to neighbourhood")
	s.retain_simulation_detail(site, 4)
	check(s.sessions.arrivals.due_step(a.id) < 0 and s.npc_schedule.due_step(a.id) >= s.clock_step + 10, "Promotion respects busy time")
	s.advance_steps(4)
	check(s.npc_schedule.due_step(a.id) < 0 and s.sessions.arrivals.due_step(a.id) > s.clock_step, "Demotion hands back live intention")
	s.advance(8)
	check(s.commands.get("extract") == 1 and s.metrics.revivals == 1 and not s.illegal, "One result after handoff")
	# A real walk from strategic to neighbourhood work crosses the footprint
	# before its return ticket. The next suburb phase need not be due.
	s = medical("STRATEGIC")
	a = s.actors[1]
	var z: Dictionary = s.actors[2]
	z.x = a.x - 1
	s.set_graffiti(s.current_block(z), "Revive point", true)
	s.reindex()
	s.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i(0, 0, 7))
	check(s.simulation_levels.level_at(a.home) == Levels.Level.STRATEGIC and
		s.simulation_levels.level_at(s.current_block(z).id) == Levels.Level.NEIGHBOURHOOD, "Split fixture")
	s.advance(129)
	check(s.strategic.actions == 2 and s.neighbourhood.actions == 2 and s.metrics.revivals == 1
		and s.turns == 0 and not s.illegal, "Walk between two collective levels")


func recovery() -> void:
	for indoor in [false, true]:
		var s := medical("LEGACY")
		var a: Dictionary = s.actors[1]
		a.inside = indoor
		a.ap = 0
		s._begin_npc_recovery(a)
		var target := 50 if indoor else 20
		s.advance_steps((25 if indoor else 20) * 300 - 1)
		check(s.turns == 0 and not a.has("ap_session") and s.npc_is_offline(a), "No planning while offline")
		s.advance_steps(1)
		check(s.turns == 1 and a.get("ap_session", {}).get("start_ap") == target, "Start work at existing recovery threshold " + str(target))
		check(a.ap == target - 1 and a.busy_until > s.now(), "Pay first action immediately on wake")


func revival() -> void:
	var s := medical("STRATEGIC")
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	z.busy_until = s.now()
	z.next_think = s.now()
	s.sessions.approach(s, z, s.current_block(a), "treatment")
	s.sessions.park(s, z)
	var before: int = s.current_block(a).id
	a.x = z.x
	a.inside = false
	s._relocate(a, before, s.current_block(a).id)
	check(s._try(a, "revive", z.id) and z.down and z.human, "Real injection")
	check(not z.has("ap_session") and s.sessions.arrivals.due_step(z.id) == z.ready_at * 10, "Injection replaces seeker work with stand deadline")


func continuation(tier: String) -> void:
	var s := medical(tier)
	for step in 1300:
		s.advance_steps(1)
		if s.commands.has("move"): break
	if not check(s.commands.has("move") and s.save_to(SAVE) == OK, "Save mid-trip " + tier): return
	var loaded := Fixture.new()
	loaded.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	loaded.configure_simulation_levels(Levels.Mode.LEGACY if tier == "LEGACY" else Levels.Mode.HYBRID, SCHEDULES[tier])
	if not check(loaded.load_from(SAVE).is_empty(), "Reload " + tier): return
	check(s.actors[1].ap_session == loaded.actors[1].ap_session and s.sessions.arrivals.due_step(1) == loaded.sessions.arrivals.due_step(1), "Restored deadlines and intention")
	s.trace.clear()
	s.advance(42)
	loaded.deadline_aware = false
	for chunk in [3, 14, 5, 398]: loaded.advance_steps(chunk)
	check(s.trace == loaded.trace and not loaded.illegal and s.metrics.revivals == 1, tier + " deterministic trace")
	check(s.actors == loaded.actors and s.metrics == loaded.metrics and s.rng.state == loaded.rng.state, tier + " identical actors and RNG")


func invalid_save() -> void:
	var s := medical("STRATEGIC")
	s.advance(123)
	check(s.save_to(SAVE) == OK, "Save pending work")
	var original = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var fallback := Fixture.new()
	fallback.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i.ZERO)
	check(fallback.load_from(SAVE).is_empty() and not fallback.actors[1].has("ap_session")
		and fallback.sessions.arrivals.next_after(fallback.clock_step) < 0, "ORIGINAL ignores B2 requests")
	for key in ["goal", "target", "safe_site", "due", "remaining", "start_ap", "secondary"]:
		var data: Dictionary = original.duplicate(true)
		data.actors[1].ap_session[key] = 9999999
		var file := FileAccess.open(SAVE, FileAccess.WRITE)
		file.store_string(JSON.stringify(data, "", true, true))
		file.close()
		check(not s.load_from(SAVE).is_empty() and s.clock_step == 6030, "Reject malformed " + key)
	s.behaviour_policy = Fixture.BehaviourPolicy.ORIGINAL
	s.advance(10)
	check(s.sessions.arrivals.due_step(1) < 0 and not s.actors[1].has("ap_session")
		and s.save_to(SAVE) == OK and fallback.load_from(SAVE).is_empty(), "Live fallback leaves a reloadable city")


func mixed_city() -> void:
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.configure_simulation_levels(Levels.Mode.HYBRID)
	if not check(s.start(307, "Private", {"mode":"random", "width":30, "height":20,
			"malls":1, "difficulty":"medium"}).is_empty(), "Generated Medium city"): return
	s.advance(930)
	for step in 1200:
		if s.sessions.arrivals.next_after(s.clock_step) > 0: break
		s.advance_steps(1)
	check(s.sessions.arrivals.next_after(s.clock_step) > 0 and s.save_to(SAVE) == OK, "Mixed city has outstanding arrivals")
	var loaded := Fixture.new()
	loaded.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	loaded.configure_simulation_levels(Levels.Mode.HYBRID)
	if not check(loaded.load_from(SAVE).is_empty(), "Reload mixed city"): return
	s.trace.clear()
	s.advance(240)
	loaded.deadline_aware = false
	loaded.advance_steps(731)
	loaded.advance_steps(1669)
	check(s.trace == loaded.trace and s.metrics == loaded.metrics and s.rng.state == loaded.rng.state, "City action order across refills and midnight")
	# Some parked actors still have their opening random fractional minute.
	# JSON can round its last bit. Check the effective deadline separately.
	for a in s.actors:
		var b: Dictionary = loaded.actors[a.id]
		var expected: Dictionary = a.duplicate()
		expected.next_think = b.next_think
		check(s._npc_due(a) == loaded._npc_due(b) and absf(a.next_think - b.next_think) < 1e-9
			and expected == b, "City identity, state, objective and deadline %d" % a.id)
	check(s.world_events.data() == loaded.world_events.data(), "City events")
	check(s.population_errors().is_empty() and loaded.population_errors().is_empty() and not s.illegal and not loaded.illegal, "Mixed city audit")
