extends "res://tests/survivor_opportunities.gd"
## B7 uses the real skill ledger, action gate, dispatch and form changes.

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	occupations()
	same_equipment()
	observations()
	lifecycle()
	safety()
	service_save()
	for schedule in SCHEDULES:
		for job in ["Firefighter", "Doctor", "NecroTech Lab Assistant", "Private"]:
			pressure(schedule, job)
		contact(schedule)
		return_turn(schedule)
	print("B7 progression %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func city(jobs: Array, zombies := 0, kind := "hospital") -> Fixture:
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, jobs, zombies, kind)
	for actor in s.actors.slice(1):
		actor.prefers_undead = false
		actor.next_think = 481.0 if actor.id == 1 else 9000.0
		actor.next_trip = 9000
		actor.wants_revive = false
	var b: Dictionary = s.blocks[Fixture.SITE]
	s.set_barricade_strength(b, 2)
	b.generator = false
	return s


func expect(s: Fixture, skill: String, label: String) -> void:
	var a: Dictionary = s.actors[1]
	var before: int = s.rng.state
	var result: String = s.npc_planner._target_skill(s, a)
	check(result == skill, "%s expected %s, got %s" % [label, skill, result])
	check(before == s.rng.state and a.npc_purchases == 0, label + " read only")
	if result != "": check(s.skill_reason(a, result).is_empty(), label + " legal")


func occupations() -> void:
	var s := city(["Private"])
	var a: Dictionary = s.actors[1]
	a.xp = 75
	expect(s, "pistol_training", "Loaded pistol")
	s.item_kind(a, "pistol").ammo = 0
	expect(s, "pistol_training", "Compatible clip")
	s.consume(a, s.item_kind(a, "pistol_clip"))
	expect(s, "free_running", "No usable rounds")
	s.give_item(a, "shotgun")
	expect(s, "shotgun_training", "Use the other gun")
	a.human_skills.erase("firearms")
	expect(s, "firearms", "Base prerequisite first")
	a.xp = 74
	expect(s, "", "No discount")
	s = city(["Medic"])
	a = s.actors[1]
	a.xp = 75
	expect(s, "firearms", "Military price with a loaded gun")
	a.xp = 150
	expect(s, "diagnosis", "Clinical follow-up")
	s = city(["Doctor"])
	a = s.actors[1]
	a.xp = 75
	expect(s, "first_aid", "Doctor improves kit yield")
	a.human_skills.append("first_aid")
	var b: Dictionary = s.current_block(a)
	b.generator = true
	b.generator_hp = Fixture.C.GENERATOR_HP
	b.fuel_until = s.minute + 100
	expect(s, "surgery", "Powered hospital")
	b.generator = false
	a.xp = 100
	a.hp = 25
	s.set_barricade_strength(b, 10)
	expect(s, "body_building", "Survival after injury")


func same_equipment() -> void:
	# Freeze equipment, skills, funds and surroundings. Only the original
	# occupation changes between the first two decisions.
	var s := city(["Firefighter"], 0, "office")
	var a: Dictionary = s.actors[1]
	a.xp = 100
	s.set_barricade_strength(s.current_block(a), 10)
	for site in s.npc_local_sites(a):
		if site.type in ["hospital", "infirmary"]: site.type = "office"
	s.block_at(a.x + 1, a.y).type = "office"
	expect(s, "free_running", "Equipped firefighter can use a roof")
	a.job = "Doctor"
	expect(s, "first_aid", "Same axe and kit, medical occupation")
	a.job = "Firefighter"
	s.give_item(a, "toolbox")
	expect(s, "construction", "Toolbox makes maintenance practical")
	a.human_skills.append("construction")
	s.give_item(a, "pistol")
	a.human_skills.append("firearms")
	expect(s, "pistol_training", "Practical accuracy beyond starting occupation")


func observations() -> void:
	var s := city(["Firefighter", "Consumer"], 0, "office")
	var a: Dictionary = s.actors[1]
	var peer: Dictionary = s.actors[2]
	var b: Dictionary = s.current_block(a)
	a.xp = 100
	expect(s, "construction", "Missing local coverage")
	peer.human_skills.append("construction")
	s.block_at(a.x + 1, a.y).type = "office"
	expect(s, "free_running", "Visible builder")
	peer.x += 1
	s.reindex()
	expect(s, "construction", "Other interior hidden")
	s.set_barricade_strength(b, 14)
	expect(s, "free_running", "High wall")
	s.set_barricade_strength(b, 2)
	s.behaviour_policy = Fixture.BehaviourPolicy.ORIGINAL
	expect(s, "free_running", "Original firefighter")
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	a.human_skills.append_array(["construction", "free_running"])
	s.give_item(a, "dna_extractor")
	s.block_at(peer.x, peer.y).type = "necrotech_lab"
	var hidden: String = s.npc_planner.progression_goal(s, a)
	s.block_at(peer.x, peer.y).type = "office"
	expect(s, hidden, "Undiscovered lab appears as office")
	a.npc_known_clinics = [Fixture.SITE + 5]
	a.npc_known_markers = [Fixture.SITE + 6]
	expect(s, "necro_employment", "Diversify into known revival work")
	a.human_skills.append("necro_employment")
	expect(s, "lab_experience", "New specialist")
	s = city(["Firefighter", "Consumer"])
	a = s.actors[1]
	a.xp = 100
	s.set_barricade_strength(s.current_block(a), 10)
	s.actors[2].hp = 28
	expect(s, "first_aid", "Axe user with kit and patient")


func safety() -> void:
	var s := city(["Doctor", "Consumer"])
	var a: Dictionary = s.actors[1]
	var other: Dictionary = s.actors[2]
	a.xp = 75
	other.infected = true
	check(not s.npc_planner.train(s, a), "Do not displace an urgent cure")
	other.infected = false
	other.hp = 10
	check(not s.npc_planner.train(s, a), "Critical patient first")
	other.hp = 50
	var b: Dictionary = s.current_block(a)
	b.ruin = 3
	check(not s.npc_planner.train(s, a), "No training in a ruin")
	b.ruin = 0
	a.inside = false
	check(not s.npc_planner.train(s, a), "No training on the street")
	a.inside = true
	a.busy_until = s.now() + 1
	check(not s.npc_planner.train(s, a) and a.xp == 75 and a.npc_purchases == 0, "Respect cooldown")


func pressure(schedule: String, job: String) -> void:
	var s := city([job, "Consumer"], 1)
	var a: Dictionary = s.actors[1]
	var target: String = {"Doctor":"first_aid", "NecroTech Lab Assistant":"lab_experience",
		"Firefighter":"construction", "Private":"pistol_training"}[job]
	var b: Dictionary = s.current_block(a)
	b.last_pounding = s.minute
	s.actors[2].hp = 31
	a.ap = 6
	a.xp = s.skill_cost(a, target)
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	if schedule == "STRATEGIC_60": s.strategic.interval_minutes = 60
	var label := schedule + "/" + job
	for step in 1300:
		s.advance_steps(1)
		if a.npc_purchases or s.last_commit.has(a.id): break
	check(a.npc_purchases == 1 and target in a.human_skills, label + " funded before routine work " + str(a.human_skills))
	# A strategic assessment may follow one or more ordinary refill boundaries.
	check(a.xp == 0 and a.ap >= 6 and s.spent == 0 and not s.last_commit.has(a.id), label + " XP only")
	check(a.last_action == "learn" and a.busy_until > s.now(), label + " occupies turn")
	check(not s.illegal and s.population_errors().is_empty(), label + " conserved")
	if target == "construction":
		check(s.reason(a, "barricade", -1, {}, true).is_empty(), label + " reinforce without pipe")


func contact(schedule: String) -> void:
	var s := city(["Firefighter"], 1)
	var a: Dictionary = s.actors[1]
	s.actors[2].inside = true
	a.xp = 100
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	for step in 1300:
		s.advance_steps(1)
		if a.npc_purchases or s.last_commit.has(a.id): break
	check(a.npc_purchases == 0 and s.last_commit.has(a.id), schedule + " handle immediate contact")


func return_turn(schedule: String) -> void:
	if schedule in ["LEGACY", "ACTIVE"]: return
	var s := city(["Firefighter"], 1)
	var a: Dictionary = s.actors[1]
	a.inside = false
	a.xp = 100
	s.begin(true, SCHEDULES[schedule])
	s.sessions.plan(s, a, "sortie", Fixture.SITE, "return", Fixture.SITE, 1, 0, 0, 8, 2)
	check(s._try(a, "enter"), schedule + " real re-entry")
	check(s.sessions.arrivals.due_step(a.id) == s.clock_step + 30, schedule + " existing allowance")
	s.advance(3)
	check("construction" in a.human_skills and a.xp == 0 and not a.has("ap_session"), schedule + " train on return")


func service_save() -> void:
	var s := city(["NecroTech Lab Assistant"])
	var a: Dictionary = s.actors[1]
	a.human_skills.append("lab_experience")
	a.inside = false
	a.xp = 100
	s.begin(true, Vector3i.ZERO)
	s.sessions.plan(s, a, "service", Fixture.SITE, "return", Fixture.SITE, 1, 0, 0, 8)
	a.ap_session.departure_hp = a.hp
	a.ap_session.demand = 1
	check(s._try(a, "enter") and a.has("ap_session"), "Funded service re-entry")
	check(a.ap_session.primary == "return" and not a.ap_session.has("demand"), "Retire service intention")
	var path := "user://b7-training.json"
	check(s.save_to(path) == OK, "Save pending training")
	var loaded := Fixture.new()
	loaded.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	loaded.configure_simulation_levels(Fixture.SimulationLevels.Mode.HYBRID, Vector3i.ZERO)
	var error := loaded.load_from(path)
	check(error.is_empty(), "Load pending training " + error)
	if not error.is_empty(): return
	s.advance(3)
	loaded.advance(3)
	var after: Dictionary = loaded.actors[1]
	check(a.npc_purchases == 1 and after.human_skills == a.human_skills and a.xp == after.xp \
		and after.npc_purchases == 1 and loaded.rng.state == s.rng.state, "Deterministic purchase after reload")


func lifecycle() -> void:
	var s := city(["Firefighter", "NecroTech Lab Assistant"])
	var a: Dictionary = s.actors[1]
	var reviver: Dictionary = s.actors[2]
	reviver.human_skills.append("lab_experience")
	s.give_item(reviver, "syringe")
	a.original_human = true
	a.zombie_skills.clear()
	a.xp = 300
	s.begin(false)
	check(s.npc_planner.train(s, a) and a.xp == 200 and "construction" in a.human_skills, "Human debit")
	s.die(a)
	check(a.down and a.wants_revive and a.xp == 200, "Death keeps balance")
	s.advance(29)
	check(s.npc_planner.train_before_standing(s, a) and "lurching_gait" in a.zombie_skills and a.xp == 100, "Seeker debit")
	check(s._try(reviver, "revive", a.id) and a.human and a.down, "Real injection")
	check(not s.npc_planner.train_before_standing(s, a) and not s.npc_planner.train(s, a), "No training while revivifying")
	s.advance(5)
	if a.down: check(s._try(a, "stand"), "Human stand")
	s.advance(1)
	if a.xp == 100: check(s.npc_planner.train(s, a), "Return to survivor training")
	check(a.xp == 0 and a.npc_purchases == 3 and "construction" in a.human_skills \
		and "lurching_gait" in a.zombie_skills and a.human_skills.size() == 3, "Both trees, one balance")
	check(s.population_errors().is_empty() and not s.illegal, "Lifecycle conservation")
