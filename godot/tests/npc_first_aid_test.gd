extends "res://tests/survivor_opportunities.gd"
## Scheduled decisions, ordinary combat rolls and legal transactions.
const Aid = preload("res://scripts/npc_utility/first_aid.gd")
const Trials = preload("res://tests/npc_behaviour_opportunities.gd")
const SAVE := "user://b4-treatment.json"
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	return ok


func _initialize() -> void:
	ledger()
	for schedule in ["LEGACY", "ACTIVE", "NEIGHBOURHOOD", "STRATEGIC"]:
		for case_name in ["injury", "infection", "critical", "street", "hidden", "stock", "zombie", "full", "down"]:
			treatment(schedule, case_name)
		for case_name in ["low", "disabled", "marker", "budget", "funded"]:
			decline(schedule, case_name)
		rolls(schedule)
	print("B4 first aid %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func ledger() -> void:
	var s := Trials.Probe.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, ["Medic", "Consumer"], 1, "hospital")
	var a: Dictionary = s.actors[1]
	var t: Dictionary = s.actors[2]
	var z: Dictionary = s.actors[3]
	var b := s.current_block(a)
	b.generator = true
	b.fuel_until = 2000
	a.human_skills.append("surgery")
	t.hp = 15
	t.infected = true
	z.hp = 49
	z.inside = true
	for actor in s.actors: actor.next_think = 2000.0
	s.give_item(a, Aid.KIT)
	s.begin(false, Vector3i.ZERO)
	s.opportunity(a)
	check(s._try(a, "heal", t.id) and t.hp == 30 and not t.infected, "Powered surgery")
	s.advance(1)
	check(not s.reason(a, "heal", 0).is_empty(), "Remote actor out of reach")
	check(s._try(a, "heal", z.id) and z.hp == 50, "Cap at missing HP")
	s.opportunity(a)
	var row := s.sample()
	var group: Dictionary = row.behaviour[s.records[a.id].key]
	check(group.xp_heal == 10 and group.hp_restored == 16 and group.heals == 2, "Actual XP, HP and kits")
	check(group.cures == 1 and group.survivor_care == 1 and group.zombie_care == 1, "Separate recipients")
	check(group.first_aid_need == 2 and group.kit_shortage == 1, "One shortage in two decisions")
	check(row.observed_patients == 1 and row.treated_patients == 1, "Unique treatment coverage")


func setup(jobs: Array, zombies: int, seed_value := 23) -> Fixture:
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(seed_value, jobs, zombies, "hospital")
	for a in s.actors:
		if not a.id: continue
		a.next_trip = 2000
		a.prefers_undead = not a.human
		a.wants_revive = false
		a.next_think = 481.0 if a.id == 1 else 2000.0
		if a.id > 1: a.busy_until = 2000.0
	return s


func begin(s: Fixture, schedule: String) -> void:
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	s.advance(120 if schedule == "STRATEGIC" else (15 if schedule == "NEIGHBOURHOOD" else 1))


func until(s: Fixture, command: String) -> bool:
	for step in 320:
		if s.commands.has(command): return true
		s.advance_steps(1)
	return check(false, "Expected " + command + " in " + str(s.trace))


func audit(s: Fixture, schedule: String) -> void:
	check(not s.illegal and s.population_errors().is_empty(), schedule + " legal and conserved")
	if schedule in ["NEIGHBOURHOOD", "STRATEGIC"]: check(s.turns == 0, "No utility turns")


func treatment(schedule: String, scenario: String) -> void:
	var zombie := scenario in ["zombie", "full", "down"]
	var s := setup(["Doctor"] if zombie else ["Doctor", "Consumer", "Private"], int(zombie or scenario == "critical"))
	var a: Dictionary = s.actors[1]
	var t: Dictionary = s.actors[2]
	t.hp = 34
	match scenario:
		"infection":
			t.hp = 50
			t.infected = true
			s.actors[3].hp = 30
		"critical":
			t.hp = 6
			s.actors[3].infected = true
			s.give_item(a, "pistol")
		"street", "hidden":
			t.inside = scenario == "hidden"
			t.x += 1
		"stock":
			t.hp = 50
			s.search_tables.hospital = {Aid.KIT:1.0}
		"zombie", "full", "down":
			a.inside = false
			if scenario == "full": t.hp = 50
			if scenario == "down":
				t.down = true
				t.hp = 0
	var hp: int = t.hp
	begin(s, schedule)
	var label := schedule + "/" + scenario + " " + str(s.trace)
	if scenario in ["full", "hidden", "down"]:
		check(not s.commands.has("heal") and Aid.kits(a) == 2 and not a.has("field_site"), label)
		check(not a.has("ap_session") or a.ap_session.secondary != "aid", "No hidden lead")
	elif scenario == "stock":
		check(s.commands.has("search") and s.spent == 1, "Search at source " + label)
		s.advance(24)
		check(Aid.kits(a) == 3 and not s.illegal, "Stock actual finds " + str(s.trace))
	else:
		if not until(s, "heal"): return
		check(t.hp == mini(hp + 5, 50) and not t.infected and Aid.kits(a) == 1, "One real kit " + label)
		check(a.xp == (0 if scenario == "infection" else 5), "Actual XP " + label)
		if scenario in ["street", "zombie"] and until(s, "enter"):
			check(a.inside and s.current_block(a).id == a.home and a.ap >= 8, "Return " + label)
			check(s.spent == (5 if scenario == "street" else 2), "Treatment AP " + str(s.trace))
	audit(s, schedule)


func fighter(seed_value: int) -> Fixture:
	var s := setup(["Medic"], 2, seed_value)
	var a: Dictionary = s.actors[1]
	s.give_item(a, Aid.KIT)
	a.human_skills.append_array(["firearms", "pistol_training", "advanced_pistol"])
	s.actors[2].x += 1
	s.actors[3].x += 4
	return s


func decline(schedule: String, scenario: String) -> void:
	var s := fighter(23)
	var a: Dictionary = s.actors[1]
	match scenario:
		"low": s.consume(a, s.item_kind(a, Aid.KIT))
		"disabled": s.whack_n_fak = false
		"marker": s.set_graffiti(s.current_block(s.actors[2]), "Revive point", true)
		"budget": a.ap = 13 - (4 if schedule == "STRATEGIC" else 0)
		"funded": a.xp = 200
	begin(s, schedule)
	check(a.get("ap_session", {}).get("secondary") != "whack", schedule + " decline " + scenario)
	if scenario in ["low", "disabled"] and until(s, "enter"):
		check(s.commands.get("attack") == 6 and s.item_kind(a,"pistol").ammo == 0 and not s.commands.has("heal"), "Ordinary sortie spends one magazine")
	if scenario in ["budget", "marker"]: check(a.inside, "Stay home " + scenario)
	audit(s, schedule)


func rolls(schedule: String) -> void:
	var miss := false
	var hit := false
	# Find both outcomes using real seeded attacks in each owner's stream.
	for seed_value in range(23, 43):
		var s := fighter(seed_value)
		var a: Dictionary = s.actors[1]
		begin(s, schedule)
		if not check(a.get("ap_session", {}).get("secondary") == "whack", schedule + " intentional strike " + str(s.trace)): return
		if not until(s, "attack"): return
		if s.actors[2].hp == 50:
			miss = true
			if not until(s, "enter"): return
			check(a.xp == 0 and Aid.kits(a) == 2 and not s.commands.has("heal"), "Miss keeps kit")
		elif not hit:
			hit = true
			check(a.ap_session.secondary == "fak" and a.xp == 5, "Paid damage before treatment")
			reload_hit(s, schedule)
			if not until(s, "enter"): return
			check(s.actors[2].hp == 50 and a.xp == 10 and Aid.kits(a) == 1, "Capped healing and XP")
			check(s.spent == 6 and s.commands.get("heal") == 1 and a.ap >= 8, "Both legs and kit paid")
			for change in ["kill", "crowd", "moved", "healed", "infection", "reserve", "marker", "stock", "funded", "switch"]:
				interrupt(schedule, seed_value, change)
		check(s.commands.get("attack") == 1 and s.item_kind(a, "pistol").ammo == 5, "One shot")
		audit(s, schedule)
		if hit and miss: break
	check(hit and miss, "Both natural roll outcomes " + schedule)


func interrupt(schedule: String, seed_value: int, change: String) -> void:
	var s := fighter(seed_value)
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	if change == "kill": z.hp = 2
	begin(s, schedule)
	if not until(s, "attack"): return
	match change:
		"kill": check(z.down and a.xp == 12, "Actual damage plus kill reward")
		"crowd", "moved":
			var other: Dictionary = s.actors[3] if change == "crowd" else z
			var old: int = s.current_block(other).id
			other.x = a.x if change == "crowd" else a.x + 3
			s._relocate(other, old, s.current_block(other).id)
		"healed": z.hp = 50
		"infection": a.infected = true
		"reserve": a.ap = 10
		"marker": s.set_graffiti(s.current_block(z), "Revive point", true)
		"stock": s.consume(a, s.item_kind(a, Aid.KIT))
		"funded": a.xp = s.skill_cost(a, s.npc_planner.progression_goal(s, a))
		"switch": s.whack_n_fak = false
	var before := Aid.kits(a)
	if not until(s, "enter"): return
	if change == "infection":
		check(a.inside and not a.infected and s.commands.get("heal") == 1 and Aid.kits(a) == before - 1
			and s.commands.attack == 1 and s.trace.any(func(e): return e[2] == "heal" and e[3] == a.id), "Cure self and withdraw " + str(s.trace))
	else:
		check(a.inside and not s.commands.has("heal") and Aid.kits(a) == before and s.commands.attack == 1, "Withdraw " + change + str(s.trace))
	audit(s, schedule)


func reload_hit(s: Fixture, schedule: String) -> void:
	var bad: Dictionary = s.actors[1].ap_session.duplicate()
	bad.strikes = 0
	check(not s.ApSessions.valid(bad, {"blocks":s.blocks, "actors":s.actors, "clock_step":s.clock_step}), "Reject follow-up without a strike")
	check(s.save_to(SAVE) == OK, "Save hit")
	var loaded := Fixture.new()
	loaded.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	loaded.configure_simulation_levels(Fixture.SimulationLevels.Mode.LEGACY if schedule == "LEGACY" else Fixture.SimulationLevels.Mode.HYBRID, SCHEDULES[schedule])
	if not check(loaded.load_from(SAVE).is_empty(), "Reload pending treatment"): return
	check(loaded.actors[1].ap_session == s.actors[1].ap_session, "Same phase and target")
	if until(loaded, "enter"):
		check(loaded.commands.get("heal") == 1 and not loaded.commands.has("attack") and loaded.actors[1].xp == 10, "Resume once")
	audit(loaded, schedule)
