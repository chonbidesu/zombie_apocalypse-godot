extends "res://tests/survivor_opportunities.gd"
## B9 follow-up. Exercise actual owner commands under a fixed local view.
const Shelter = preload("res://scripts/shelter_work.gd")
const Hunt = Fixture.ZombieSession
var checks := 0
var failures := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	weapons()
	emergency_care()
	pressure()
	for schedule in SCHEDULES:
		queue(schedule)
		infection(schedule)
		siege_trail(schedule)
	patrol()
	offices()
	print("B9 strategic balance %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func city(job: String, zombies: int) -> Fixture:
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23,[job],zombies,"office")
	s.actors[1].prefers_undead = false
	s.actors[1].next_think = 481.0
	s.actors[1].next_trip = 9000
	return s


func weapons() -> void:
	var s := city("Medic",1)
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	z.inside = true
	a.equipped = s.item_kind(a,"pistol").uid
	s.begin(false)
	var before: int = s.rng.state
	check(not s._try(a,"attack",z.id) and not s._try(a,"attack",z.id,{"unarmed":true}),"No untrained gun or fists")
	a.equipped = -1
	check(not s._try(a,"attack",z.id) and a.ap == 50 and before == s.rng.state,"No implicit punch or debit")
	s.give_item(a,"fire_axe")
	check(s.AI.best_weapon(s,a,z).kind == "fire_axe","Untrained medic uses melee")
	a.job = "Private"
	z.inside = false
	s.reindex()
	a.human_skills = ["firearms"]
	a.xp = 75
	check(s.npc_planner.train(s,a) and "hand_to_hand" in a.human_skills,"Buy melee prerequisite")
	a.xp = 75
	check(s.npc_planner.progression_goal(s,a) == "axe_proficiency","Finish the axe track")
	a.human_skills.append_array(["axe_proficiency","construction","first_aid","necro_employment"])
	a.xp = 150
	check(s.npc_planner.progression_goal(s,a) == "lab_experience","Cross-train a fighter in revival")
	for i in 3: s.give_item(a,"first_aid_kit")
	a.xp = 0
	check(not s.npc_planner.Aid.spare_for_xp(s,a),"A cross-trained fighter saves kits for survivors")
	s.behaviour_policy = Fixture.BehaviourPolicy.ORIGINAL
	z.inside = true
	s.reindex()
	a.busy_until = 0
	check(s._try(a,"attack",z.id,{"unarmed":true}),"Original fallback retained")


func emergency_care() -> void:
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23,["Firefighter","Scout"],0,"office")
	var helper: Dictionary = s.actors[1]
	var patient: Dictionary = s.actors[2]
	patient.hp = 1
	patient.infected = true
	s.begin(true,Vector3i.ZERO)
	check(s.npc_planner.Aid.local(s,helper,s.current_block(helper),[helper,patient]),"Non-medic helps infected neighbour")
	check(not patient.infected and patient.hp == 6 and helper.ap == 49 and helper.xp == 5
		and s.item_kind(helper,"first_aid_kit").is_empty() and not s.illegal,"Real kit, price and reward")


func pressure() -> void:
	var s := city("Firefighter",2)
	var z: Dictionary = s.actors[2]
	var b := s.current_block(z)
	s.set_barricade_strength(b,10)
	for i in Hunt.REBUILT:
		if i == 20:
			s.minute += 720
			check(Hunt.investigate(s,z,b),"Another session can continue the attack")
		s.set_barricade_strength(b,9)
		Hunt.pounding(s,z,b,10)
		s.set_barricade_strength(b,10)
	check(Hunt.stalled(s,z,b),"Defenders replace every hit even with support")
	z.zombie_skills.append("scent_trail")
	var defender: Dictionary = s.actors[1]
	s.start_scent_trail(z,defender)
	check(Hunt.trail(s,z).is_empty() and s.scent_trail_target(z) == defender,"Unchanged address does not refresh stalled siege")
	defender.x += 1
	check(Hunt.trail(s,z) == defender,"A moved scent source is a fresh lead")
	defender.x -= 1
	s.set_barricade_strength(b,8)
	check(Hunt.trail(s,z) == defender,"Visible net damage reopens the trail")
	check(Hunt.investigate(s,z,b),"Net progress restores a viable attack")
	s.set_barricade_strength(b,10)
	z.memory = b.id
	z.memory_until = s.minute + 30
	z.npc_signal = "groan"
	check(Hunt.investigate(s,z,b) and not z.has("siege_observation"),"A fresh call supersedes the stall")


func siege_trail(schedule: String) -> void:
	var s := city("Firefighter",1)
	var z: Dictionary = s.actors[2]
	var b := s.current_block(z)
	s.set_barricade_strength(b,10)
	s.actors[1].busy_until = 9000
	z.next_think = 481.0
	z.zombie_skills.append("scent_trail")
	s.begin(schedule != "LEGACY",SCHEDULES[schedule])
	if schedule == "STRATEGIC_60": s.strategic.interval_minutes = 60
	s.start_scent_trail(z,s.actors[1])
	for i in Hunt.REBUILT: Hunt.pounding(s,z,b,10)
	s.advance(120 if schedule.begins_with("STRATEGIC") else (15 if schedule == "NEIGHBOURHOOD" else 1))
	check(s.commands.has("move") and not s.commands.has("break") and not s.illegal, schedule+" disperse from unchanged scent "+str(s.trace))


func queue(schedule: String) -> void:
	var s := city("NecroTech Lab Assistant",3)
	var a: Dictionary = s.actors[1]
	var site: Dictionary = s.blocks[a.home-3]
	site.type = "church"
	s.initialize_block(site)
	s.rebuild_geography_index()
	a.human_skills.append("lab_experience")
	for i in 3: s.give_item(a,"syringe")
	for z in s.actors.slice(2):
		z.x = site.x
		z.busy_until = 9000
		z.next_think = 9000
		z.wants_revive = z.id != 2
		z.original_human = z.wants_revive
		z.human_skills = ["construction"] if z.wants_revive else []
	s.begin(schedule != "LEGACY",SCHEDULES[schedule])
	if schedule == "STRATEGIC_60": s.strategic.interval_minutes = 60
	check(not site.revive_point and s.npc_planner._local_revival_target(s,s.actors[3],false).get("id") == site.id,schedule+" common street")
	s.advance(190)
	check(s.actors[3].human and s.actors[4].human and not s.actors[2].human,schedule+" treat only verified patients "+str(s.commands))
	check(s.metrics.revivals == 2 and not s.illegal,schedule+" legal injections")
	check(s.population_errors().is_empty(),schedule+" finite population")


func patrol() -> void:
	var s := city("Volunteer",0)
	var a: Dictionary = s.actors[1]
	var b: Dictionary = s.blocks[a.home + 3]
	b.type = "hospital"
	s.initialize_block(b)
	b.ruin = 3
	b.ruined_at = s.minute
	a.next_trip = s.minute
	s.set_barricade_strength(s.current_block(a),10)
	s.rebuild_geography_index()
	s.begin(true,Vector3i.ZERO)
	check(Shelter.patrol(s,a,s.current_block(a)),"Begin a funded inspection")
	check(s.save_to("user://inspection.json") == OK,"Save en route")
	var copy := city("Volunteer",0)
	copy.configure_simulation_levels(Fixture.SimulationLevels.Mode.HYBRID,Vector3i.ZERO)
	check(copy.load_from("user://inspection.json").is_empty(),"Reload patrol")
	s.advance(120)
	copy.advance(120)
	check(b.ruin == 0 and s.commands.has("repair") and not s.illegal,"Pay to repair a newly visible ruin "+str(s.trace))
	check(copy.trace == s.trace.slice(1),"Replay inspection after load")


func offices() -> void:
	var moves := []
	for kind in ["office","necrotech_lab"]:
		var s := city("NecroTech Lab Assistant",0)
		var a: Dictionary = s.actors[1]
		a.next_trip = s.minute
		a.human_skills.append("lab_experience")
		var site: Dictionary = s.blocks[a.home+4]
		site.type = kind
		s.initialize_block(site)
		s.rebuild_geography_index()
		s.begin(true,Vector3i.ZERO)
		check(s.npc_planner.supplies.lab_trip(s,a,s.current_block(a)),"Survey across district line")
		s.advance(6)
		moves.append(s.trace.duplicate(true))
		check(a.npc_known_clinics.is_empty(),"Unknown office identity before arrival")
		s.advance(60)
		check((site.id in a.npc_known_clinics) == (kind == "necrotech_lab"),"Confirm only on approach")
	check(moves[0] == moves[1],"Indistinguishable remote addresses")


func infection(schedule: String) -> void:
	var s := city("Private",1)
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	a.infected = true
	z.inside = true
	z.busy_until = 9000.0
	s.give_item(a,"first_aid_kit")
	s.begin(schedule != "LEGACY",SCHEDULES[schedule])
	s.advance(125)
	check(not s.trace.is_empty() and s.trace[0][2] == "heal" and not a.infected and not s.illegal,schedule+" cure before contact")
	var t := city("Scout",0)
	var scout: Dictionary = t.actors[1]
	scout.infected = true
	var site := t.current_block(scout)
	site.type = "hospital"
	t.initialize_block(site)
	t.begin(schedule != "LEGACY",SCHEDULES[schedule])
	check(t.npc_planner.supplies.seek_cure(t,scout,site) and scout.last_action == "search" and scout.hp == 49,schedule+" legal paid kit search while infected")
	var patient := city("Scout",0)
	var p: Dictionary = patient.actors[1]
	p.infected = true
	p.hp = 1
	patient.begin(schedule != "LEGACY",SCHEDULES[schedule])
	check(not patient._try(p,"leave") and p.hp == 1 and p.ap == 50, schedule+" avoid fatal spending")
	patient.give_item(p,"first_aid_kit")
	check(patient._try(p,"heal",p.id) and p.hp == 6 and p.ap == 49 and not p.infected, schedule+" spend the last safe action on treatment")
