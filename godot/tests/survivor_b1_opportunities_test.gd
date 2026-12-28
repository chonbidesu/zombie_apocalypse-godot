extends "res://tests/survivor_opportunities.gd"
## B1 uses the same real clocks, actors, validation and schedules as the
## historical trials. Leave their case ordering and B0 evidence intact.
const ASSISTANT := "NecroTech Lab Assistant"
const Field = preload("res://scripts/npc_utility/field_work.gd")
var checks := 0
var failures := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	transfers()
	for schedule in SCHEDULES:
		cleanup(schedule, false)
		cleanup(schedule, true)
		for scenario in ["success", "brain_rot", "already_taken", "blocked", "ruined", "low", "medic", "multiple"]:
			outing(schedule, scenario)
	save_and_roof()
	print("B1 opportunities %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func city(jobs: Array, zombies := 0) -> Fixture:
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, jobs, zombies, "necrotech_lab")
	for a in s.actors:
		a.next_think = s.now() + 1000
		# Reaction tickets can advance next_think. Hold the opportunity in
		# place as in the historical sample control, including across load.
		if not a.human: a.busy_until = a.next_think
		a.next_trip = s.minute + 1000
		a.prefers_undead = false
	return s


func begin(s: Fixture, schedule: String) -> void:
	s.actors[1].next_think = s.now() + 1
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	if schedule == "STRATEGIC_60": s.strategic.interval_minutes = 60


func transfers() -> void:
	var s := city([ASSISTANT, "Doctor", "Consumer"])
	var a: Dictionary = s.actors[1]
	var p := s.player()
	p.x = a.x
	p.y = a.y
	p.inside = true
	s.begin(false)
	a.trust["0"] = 100
	var uid: int = a.inventory[0].uid
	check(not s._try(a, "give", p.id, {"uid":uid}), "Decline essential gift")
	check(not s._try(a, "drop", -1, {"uid":uid}), "Decline essential drop")
	check(s._spare_item(a, p).is_empty(), "No request candidate at full trust")
	check(s._try(p, "request", a.id) and a.inventory[0].uid == uid, "Reject voluntary transfer")
	s.give_item(a, "dna_extractor")
	var spare: int = a.inventory.back().uid
	check(s._spare_item(a, p).uid == uid, "Spare available")
	s.advance(10)
	s.rng.seed = 23
	check(s._try(p, "request", a.id) and not s.item_by_uid(p, uid).is_empty(), "Successful request transfers exact spare")
	check(a.inventory.size() == 1 and a.inventory[0].uid == spare and s._spare_item(a, p).is_empty(), "Recheck last copy")
	s.advance(2)
	p.human_skills.append("necro_employment")
	check(s._try(p, "give", a.id, {"uid":uid}), "Player may give last extractor")
	check(s._try(a, "give", p.id, {"uid":uid}), "NPC may give duplicate")
	s.advance(2)
	check(s._try(p, "drop", -1, {"uid":uid}), "Player may drop last extractor")
	var other: Dictionary = s.actors[3]
	s.give_item(other, "dna_extractor")
	var tool: Dictionary = other.inventory.back()
	check(s.npc_can_spare(other, tool), "Obsolete extractor")
	other.supply_kind = "dna_extractor"
	check(not s.npc_can_spare(other, tool), "Current objective")
	other.supply_kind = ""
	other.human_skills.append("necro_employment")
	check(not s.npc_can_spare(other, tool), "Learned specialization")
	var doctor: Dictionary = s.actors[2]
	check(s._try(doctor, "give", a.id, {"uid":doctor.inventory[0].uid}), "Share spare kit")
	s.advance(1)
	check(not s._try(doctor, "drop", -1, {"uid":doctor.inventory[0].uid}), "Protect last medical kit")
	s.behaviour_policy = Fixture.BehaviourPolicy.ORIGINAL
	check(s._try(a, "drop", -1, {"uid":spare}), "ORIGINAL retains B0 disposal")
	check(not s.illegal, "Transfers validated")


func cleanup(schedule: String, duplicate: bool) -> void:
	var s := city([ASSISTANT])
	var a: Dictionary = s.actors[1]
	if duplicate: s.give_item(a, "dna_extractor")
	while s.encumbrance(a) < 100: s.give_item(a, "book")
	var retained: int = a.inventory[int(duplicate)].uid
	a.supply_kind = "baseball_bat"
	a.supply_goal = a.home
	begin(s, schedule)
	s.advance(130 if schedule.begins_with("STRATEGIC") else 24)
	check(s.commands.get("drop", 0) > 0, schedule + " clean full pack")
	check(s.commands.get("search", 0) > 0, schedule + " use released capacity")
	check(a.inventory.filter(func(i): return i.kind == "dna_extractor").size() == 1 and not s.item_by_uid(a, retained).is_empty(), schedule + " keep last UID")
	check(not s.illegal and s.population_errors().is_empty(), schedule + " cleanup audit")


func outing(schedule: String, scenario: String) -> void:
	var medic := scenario == "medic"
	var s := city(["Doctor", "Private"] if medic else [ASSISTANT], 0 if medic else (2 if scenario == "multiple" else 1))
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	var b := s.current_block(a)
	var alt := s.block_at(a.x + 1, a.y)
	alt.type = "hospital"
	s.initialize_block(alt)
	s.set_barricade_strength(b, 10)
	s.set_barricade_strength(alt, 10)
	if medic:
		a.inside = false
		z.inside = false
		z.hp = 20
	else:
		z.wants_revive = scenario == "multiple"
		z.human_skills = []
		if scenario == "multiple": s.actors[3].wants_revive = true
		if scenario == "brain_rot": z.zombie_skills.append("brain_rot")
	var interval := 120 if schedule == "STRATEGIC" else (60 if schedule == "STRATEGIC_60" else 15)
	if scenario == "low": a.ap = 10 - interval / 30
	begin(s, schedule)
	var label := schedule + "/" + scenario
	var changed := false
	for tick in (interval * 2 + 15) * 10:
		s.advance_steps(1)
		if not changed and a.last_action == "leave" and scenario == "already_taken":
			z.tagged_until = s.minute + 60
			changed = true
		if not changed and a.last_action == "extract":
			if scenario == "blocked": s.set_barricade_strength(b, 21)
			if scenario == "ruined": b.ruin = 3
			changed = true
		if a.last_action == "enter" or (scenario == "low" and tick >= interval * 10): break
	var actual := s.trace.map(func(row): return row[2])
	var expected := ["leave", "extract", "enter"]
	match scenario:
		"medic": expected = ["heal", "enter"]
		"low": expected = []
		"brain_rot", "already_taken": expected = ["leave", "enter"]
		"blocked", "ruined": expected = ["leave", "extract", "move", "enter"]
		"multiple": expected = ["leave", "extract", "extract", "enter"]
	check(actual == expected, label + " actions " + str(actual))
	check(a.inside and (scenario not in ["blocked", "ruined"] or s.current_block(a).id == alt.id), label + " shelter")
	check(a.xp == (5 if medic else 4 * expected.count("extract")), label + " earned XP")
	check(not s.illegal and s.spent == expected.size() and s.population_errors().is_empty(), label + " action ledger")
	if scenario == "low": check(not Field.budget(s, a, b, "extract"), label + " return reserve")


func save_and_roof() -> void:
	var s := city([ASSISTANT], 1)
	var a: Dictionary = s.actors[1]
	var b := s.current_block(a)
	var z: Dictionary = s.actors[2]
	z.x += 1
	var lab := s.current_block(z)
	lab.type = "hospital"
	s.initialize_block(lab)
	s.set_barricade_strength(b, 21)
	a.human_skills.append("free_running")
	s.begin(false)
	check(Field.depart(s, a, lab) and a.inside and s.current_block(a).id == lab.id, "Use legal roof connection")
	var path := "user://b1-field.json"
	check(s.save_to(path) == OK, "Save pending outing")
	var loaded := Fixture.new()
	loaded.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	check(loaded.load_from(path).is_empty() and loaded.actors[1].field_site == lab.id, "Restore pending outing")
	for run in [s, loaded]:
		var worker: Dictionary = run.actors[1]
		for action in ["leave", "extract", "enter"]:
			run.advance(1)
			run._npc_turn(worker)
			check(worker.last_action == action, "Resume after roof hop %s, got %s" % [action, worker.last_action])
		check(worker.ap == 46 and worker.inside and not run.illegal, "No free travel")
