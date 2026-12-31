extends "res://tests/survivor_opportunities.gd"
## Real action gates, loot rolls, scheduling and saves. The scarcity control
## only lowers the relative syringe weight in its own test city.
const Supplies = preload("res://scripts/npc_utility/supplies.gd")
const Trials = preload("res://tests/npc_behaviour_opportunities.gd")
const JOB := "NecroTech Lab Assistant"
const LAB := "necrotech_lab"
const SAVE := "user://b5-stock.json"
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	return ok


func _initialize() -> void:
	deadlines()
	known_labs()
	capacity()
	manufacture()
	ledger()
	for schedule in ["LEGACY", "ACTIVE", "NEIGHBOURHOOD", "STRATEGIC"]:
		progression(schedule)
		for condition in ["unpowered", "powered", "ruined", "packed", "essentials", "target"]:
			restock(schedule, condition)
		continuation(schedule)
	print("B5 NecroTech %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func city(kind := LAB, trained := true, zombies := 0) -> Fixture:
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, [JOB], zombies, kind)
	var a: Dictionary = s.actors[1]
	if trained: a.human_skills.append("lab_experience")
	a.prefers_undead = false
	a.next_think = 481.0
	a.next_trip = 9000
	s.current_block(a).generator = false
	for z in s.actors.slice(2):
		z.busy_until = 9000.0
		z.next_think = z.busy_until
		z.wants_revive = false
	return s


func light(s: Fixture) -> void:
	var b: Dictionary = s.blocks[Fixture.SITE]
	b.generator = true
	b.generator_hp = Fixture.C.GENERATOR_HP
	b.fuel_until = 9000


func progression(schedule: String) -> void:
	for state in ["fresh", "tagged", "crowded", "infected", "funded"]:
		var s := city("hospital", false, 2 if state == "crowded" else 1)
		var a: Dictionary = s.actors[1]
		var uid: int = a.inventory[0].uid
		var price: int = s.skill_cost(a, "lab_experience")
		a.xp = price - 4
		s.set_barricade_strength(s.current_block(a), 10)
		for z in s.actors.slice(2):
			z.x += 1
			if state == "tagged": z.tagged_until = s.minute + 400
		if state == "infected": a.infected = true
		if state == "funded":
			a.xp = price
			a.ap = 4
		s.begin(schedule != "LEGACY", SCHEDULES[schedule])
		var label: String = schedule + "/" + state
		for step in 1450:
			s.advance_steps(1)
			if a.npc_purchases: break
		var qualifies: bool = state in ["fresh", "funded"]
		check(s.commands.get("extract", 0) == int(state == "fresh"), label + " eligible sample only")
		check(("lab_experience" in a.human_skills) == qualifies and a.npc_purchases == int(qualifies), label + " qualification")
		check(a.xp == (0 if qualifies else price - 4), label + " exact XP debit")
		if state == "fresh":
			check(s.trace.map(func(row): return row[2]) == ["leave", "move", "extract", "move", "enter"], label + " funded retreat " + str(s.trace))
			check(a.inside and a.last_action == "learn" and s.clock_step - s.trace.back()[0] <= 50, label + " prompt purchase under cover")
		check(not s.item_by_uid(a, uid).is_empty() and not s.illegal, label + " scanner and legal commands")


func restock(schedule: String, condition: String) -> void:
	var s := city()
	var a: Dictionary = s.actors[1]
	var b := s.current_block(a)
	var uid: int = a.inventory[0].uid
	var label := schedule + "/" + condition
	if condition == "powered": light(s)
	if condition == "ruined": b.ruin = 3
	if condition in ["packed", "essentials"]:
		s.give_item(a, "first_aid_kit")
		while s.encumbrance(a) < 100: s.give_item(a, "first_aid_kit")
		if condition == "packed":
			s.consume(a, a.inventory.back())
			s.give_item(a, "book")
	if condition == "target":
		s.syringe_minimum = 2
		s.syringe_desired_min = 4
		s.syringe_desired_max = 4
		for i in 3: s.give_item(a, "syringe")
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	if condition in ["powered", "unpowered"]:
		check(is_equal_approx(s.item_search_chance(b, "syringe", a), 0.175 if condition == "powered" else 0.125), label + " ordinary odds")
	s.advance(175)
	if condition in ["ruined", "essentials"]:
		check(not s.commands.has("search") and not s.commands.has("drop"), label + " decline " + str(s.commands))
		check(Supplies.syringes(a) == 0, label + " no stock")
	elif condition == "packed":
		check(s.commands.get("drop") == 1 and s.commands.has("search"), label + " release capacity")
		check(s.item_kind(a, "book").is_empty() and a.inventory.filter(func(i): return i.kind == "first_aid_kit").size() == 47, label + " keep essentials")
	else:
		if condition != "target":
			check(s.commands.get("search", 0) >= 8, label + " repeat after misses")
		s.advance(4200)
		var goal := Supplies.syringe_target(s, a)
		check(goal == 4 if condition == "target" else goal >= 8 and goal <= 12, label + " target")
		check(Supplies.syringes(a) == goal, label + " stockpiled %d of %d" % [Supplies.syringes(a), goal])
		check(s.commands.search >= goal - (3 if condition == "target" else 0) and a.inside, label + " paid searches")
	check(not s.item_by_uid(a, uid).is_empty() and not s.commands.has("manufacture"), label + " retain final scanner")
	check(not s.illegal and s.population_errors().is_empty(), label + " legal ledger")


func continuation(schedule: String) -> void:
	var s := city()
	light(s)
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	for step in 1450:
		s.advance_steps(1)
		if s.commands.get("search", 0) >= 3: break
	if not check(s.commands.get("search") == 3 and s.save_to(SAVE) == OK, schedule + " save after third attempt"): return
	var t := Fixture.new()
	t.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	var modes := Fixture.SimulationLevels.Mode
	t.configure_simulation_levels(modes.LEGACY if schedule == "LEGACY" else modes.HYBRID, SCHEDULES[schedule])
	if not check(t.load_from(SAVE).is_empty(), schedule + " reload"): return
	check(t.actors[1].ap_session == s.actors[1].ap_session and t.actors[1].ap_session.searches == 3, schedule + " attempts preserved")
	s.trace.clear()
	s.advance(260)
	t.deadline_aware = false
	t.advance(260)
	check(t.trace == s.trace and t.commands.get("search", 0) >= 5, schedule + " ordered continuation")
	check(t.actors == s.actors and t.metrics == s.metrics and t.rng.state == s.rng.state, schedule + " identical inventory, AP and RNG")


func deadlines() -> void:
	var jobs: Array = []
	jobs.resize(2000)
	jobs.fill("Consumer")
	jobs[-1] = JOB
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, jobs, 0, "hospital")
	var slots := {}
	for actor in s.actors.slice(1, 2000):
		actor.x = 1
		actor.y = 1
		actor.next_think = 9000.0
		slots[Supplies.early_deadline(s, actor)] = true
	check(slots.size() == 60 and slots.keys().max() <= 559, "Bounded, staggered first departures")
	var a: Dictionary = s.actors[2000]
	a.human_skills.append("lab_experience")
	a.prefers_undead = false
	var due := Supplies.early_deadline(s, a)
	check(a.next_trip == 6500 and due >= 500 and due < 560, "High ID ordinary and urgent deadlines")
	for i in 2: s.give_item(a, "syringe")
	check(s.wanted_supply(a) == "syringe" and not s.npc_can_spare(a, a.inventory.back()), "Below minimum with two doses")
	var site: Dictionary = s.blocks[a.home + 1]
	site.type = LAB
	s.initialize_block(site)
	a.next_think = due
	s.begin(false)
	s.advance(due - 481)
	check(s.trace.is_empty(), "No premature movement")
	s.advance(28)
	check(s.commands.has("search") and s.trace[0][0] == due * 10, "High ID searches despite two syringes " + str(s.commands))
	check(not s.illegal and s.trace.all(func(row): return row[1] == a.id), "Only the technician took actions")
	a.next_trip = s.minute + 60
	check(Supplies.early_deadline(s, a) == a.next_trip, "Preserve retreat cooldown")


func known_labs() -> void:
	for condition in ["known", "unknown", "ruined", "minimum"]:
		var s := city("hospital")
		var a: Dictionary = s.actors[1]
		var site: Dictionary = s.blocks[a.home + 3]
		site.type = LAB
		s.initialize_block(site)
		if condition == "ruined": site.ruin = 3
		if condition == "minimum":
			for i in 3: s.give_item(a, "syringe")
		if condition != "unknown": a.npc_known_clinics = [site.id]
		a.next_trip = s.minute
		s.begin(true, Vector3i.ZERO)
		var depart: bool = s.npc_planner.supplies.lab_trip(s, a, s.current_block(a))
		check(depart == (condition in ["known", "ruined"]), condition + " use remembered lead only")
		if not depart: continue
		check(a.supply_goal == site.id and a.supply_kind == "syringe", condition + " selected known lab")
		# Eight searches plus outward and return legs now take up to
		# seventeen 3-minute follow-ups from a three-block departure.
		s.advance(51)
		check(s.commands.has("search") == (condition == "known"), condition + " recheck visible condition")
		check(a.inside and s.current_block(a).id == a.home and not s.illegal, condition + " returned with reserve")


func capacity() -> void:
	var s := city()
	var a: Dictionary = s.actors[1]
	var b := s.current_block(a)
	var scanner: int = a.inventory[0].uid
	s.give_item(a, "book")
	while s.encumbrance(a) < 98: s.give_item(a, "first_aid_kit")
	s.begin(true, Vector3i.ZERO)
	check(s.npc_planner.supplies.lab_trip(s, a, b) and a.last_action == "search", "Use the last available space before cleanup")
	s.advance(145)
	check(not s.illegal and not s.item_by_uid(a, scanner).is_empty(), "Nearly full pack retains the scanner")
	for i in s.trace.size():
		if s.trace[i][2] == "drop": check(i > 0 and s.trace[i][8] == 0, "Only discard after searching")

	var t := city()
	var tech: Dictionary = t.actors[1]
	t.syringe_minimum = 5
	t.syringe_desired_min = 3
	t.syringe_desired_max = 4
	check(Supplies.syringe_target(t, tech) == 5, "A configured minimum takes precedence")
	for i in 5: t.give_item(tech, "syringe")
	check(not t.npc_can_spare(tech, tech.inventory.back()), "Protect the configured minimum")
	t.give_item(tech, "syringe")
	check(t.npc_can_spare(tech, tech.inventory.back()), "Allow a real surplus")
	t.behaviour_policy = Fixture.BehaviourPolicy.ORIGINAL
	t.consume(tech, tech.inventory.back())
	t.consume(tech, tech.inventory.back())
	check(t.wanted_supply(tech) != "syringe" and t.npc_can_spare(tech, tech.inventory.back()), "Original policy ignores targets")


func manufacture() -> void:
	for state in ["ordinary", "scarce", "unlit", "untrained", "reserve", "discount"]:
		var s := city()
		var a: Dictionary = s.actors[1]
		if state != "unlit": light(s)
		if state != "untrained": a.human_skills.append("necronet")
		if state != "ordinary":
			s.search_tables = s.search_tables.duplicate(true)
			s.search_tables[LAB].syringe = 0.01
		if state == "reserve": a.ap = 28
		if state == "discount": a.scout_site = a.home
		s.begin(false)
		var before: int = a.ap
		check(s.npc_planner.supplies.lab_trip(s, a, s.current_block(a)), state + " work in lab")
		if state == "scarce":
			check(a.last_action == "manufacture" and Supplies.syringes(a) == 1 and a.ap == before - 20, "Legal manufacture")
		else:
			check(a.last_action == "search" and a.ap == before - (0 if state == "discount" else 1), state + " prefer legal search")
		check(not s.illegal, state + " ordinary AP and facility checks")


func ledger() -> void:
	var s := Trials.Probe.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, [JOB], 0, LAB)
	var a: Dictionary = s.actors[1]
	a.xp = s.skill_cost(a, "lab_experience")
	a.next_think = 2000.0
	s.begin(false, Vector3i.ZERO)
	s.advance(2)
	check(s.npc_planner.train(s, a), "Observed purchase")
	s.advance(3)
	for i in 40:
		if not s.item_kind(a, "syringe").is_empty(): break
		check(s._try(a, "search"), "Ordinary search")
		s.advance(1)
	var stats: Dictionary = s.sample().necrotech
	check(stats.qualified_before_death == 1 and stats.purchase_delay_steps == 20, "Qualification exposure")
	check(stats.get("found") == 1 and stats.search_ap == s.spent, "Successful search and cost")
	check(stats.empty_steps == stats.tech_steps - 10 and stats.scanner_carriers == 1, "Stockout ends on acquisition")
	s.die(a)
	s.advance(5)
	check(s.sample().necrotech.tech_steps == stats.tech_steps, "Exclude time undead")
