extends "res://tests/survivor_opportunities.gd"
## B9. Use the real owner, command validator, clocks, costs and RNG.
const Hunt = Fixture.ZombieSession
const SAVE := "user://b9.json"
var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	for schedule in ["LEGACY", "ACTIVE", "NEIGHBOURHOOD", "STRATEGIC"]:
		contact(schedule)
		ruin(schedule)
		treatment(schedule)
		siege(schedule)
	standing()
	signals()
	pressure()
	clinic()
	cold_reload()
	for human in [false, true]: response(human)
	print("B9 zombie sessions %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func setup(jobs := [], count := 1) -> Fixture:
	var s := Fixture.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, jobs, count, "hospital")
	for a in s.actors:
		if not a.id: continue
		a.next_think = 481.0
		a.next_trip = 2000
		a.wants_revive = false
		a.prefers_undead = not a.human
	return s


func start(s: Fixture, schedule: String) -> void:
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	s.advance(120 if schedule == "STRATEGIC" else (15 if schedule == "NEIGHBOURHOOD" else 1))


func audit(s: Fixture, schedule: String) -> void:
	check(not s.illegal and s.population_errors().is_empty(), schedule + " legal work and roster")
	if schedule in ["NEIGHBOURHOOD", "STRATEGIC"]: check(s.turns == 0, "No detailed planner")


func contact(schedule: String) -> void:
	var s := setup(["Private"])
	var target: Dictionary = s.actors[1]
	target.next_think = 2000.0
	var z: Dictionary = s.actors[2]
	z.inside = true
	z.ap = 1
	if schedule in ["ACTIVE", "LEGACY"]:
		z.zombie_skills.append_array(["feeding_groan", "bellow"])
		# A visible player remains an ordinary legal target with one AP left.
		target.inside = false
		s.player().x = z.x
		s.player().y = z.y
		s.player().inside = true
	start(s, schedule)
	var player := schedule in ["ACTIVE", "LEGACY"]
	if s.commands.has("groan"): s.advance(3)
	check(s.trace.any(func(row): return row[2] == "attack" and row[3] == (0 if player else 1)),
		schedule + " funded strike " + str(s.trace))
	if player: check(z.ap == 0 and not s.commands.has("groan"), "Spend last AP on live prey")
	audit(s, schedule)


func standing() -> void:
	for gait in [false, true]:
		for penalty in [0, 5]:
			var s := setup(["Private"])
			var target: Dictionary = s.actors[1]
			target.inside = false
			target.x += 1
			target.next_think = 2000.0
			var z: Dictionary = s.actors[2]
			if gait: z.zombie_skills.append_array(["ankle_grab", "lurching_gait"])
			z.down = true
			z.hp = 0
			z.headshot = penalty
			z.ready_at = 482
			var price: int = (1 if gait else 10) + penalty
			var travel := 1 if gait else 2
			z.ap = price + travel + 1
			start(s, "LEGACY")
			check(s.trace.is_empty(), "No early stand")
			s.advance(10)
			var actions := s.trace.filter(func(row): return row[1] == z.id)
			check(actions.map(func(row): return row[2]) == ["stand", "move", "attack"], "Stand then close " + str(s.trace))
			check(actions.map(func(row): return row[8]) == [price, travel, 1] and z.ap == 0, "Headshot, mobility and strike paid")
			audit(s, "LEGACY")
	var short := setup(["Private"])
	var hunter: Dictionary = short.actors[2]
	short.actors[1].x += 1
	short.actors[1].inside = false
	short.actors[1].next_think = 2000.0
	hunter.ap = 2
	start(short, "LEGACY")
	check(short.trace.is_empty() and hunter.ap == 2, "No unfunded pursuit")


func ruin(schedule: String) -> void:
	var s := setup()
	var z: Dictionary = s.actors[1]
	z.inside = true
	var b := s.current_block(z)
	start(s, schedule)
	s.advance(260 if schedule == "STRATEGIC" else 32)
	check(b.ruin == 3 and s.commands.get("ransack") == 5 and s.commands.get("ruin") == 1,
		schedule + " cleared room " + str(s.trace))
	check(s.commands.has("move"), schedule + " disperse after ruin")
	audit(s, schedule)


func treatment(schedule: String) -> void:
	var s := setup()
	var z: Dictionary = s.actors[1]
	z.original_human = true
	z.prefers_undead = false
	z.wants_revive = true
	var point: Dictionary = s.blocks[Fixture.SITE + 1]
	s.set_graffiti(point, "Revive point", true)
	start(s, schedule)
	s.advance(18)
	check(s.current_block(z).id == point.id and not z.inside and s.trace.size() == 1, schedule + " wait outside " + str(s.trace))
	check(z.wants_revive and s.metrics.revivals == 0, "Arrival is not treatment")
	audit(s, schedule)


func siege(schedule: String) -> void:
	var s := setup(["Firefighter"])
	var h: Dictionary = s.actors[1]
	h.next_think = 2000.0
	s.set_barricade_strength(s.blocks[Fixture.SITE], 1)
	start(s, schedule)
	check(s.trace[0][2] == "break", schedule + " visible wall without hidden occupants")
	s.advance(260 if schedule == "STRATEGIC" else 40)
	check(s.commands.has("enter") and s.commands.has("attack"), schedule + " breach then attack " + str(s.trace))
	audit(s, schedule)


func signals() -> void:
	for call in ["groan", "bellow"]:
		var s := setup(["Private"], 3)
		var source: Dictionary = s.actors[2]
		var hunter: Dictionary = s.actors[3]
		var seeker: Dictionary = s.actors[4]
		source.inside = true
		source.zombie_skills.append("feeding_groan" if call == "groan" else "bellow")
		hunter.x -= 3 if call == "groan" else 7
		seeker.x = hunter.x
		seeker.wants_revive = true
		hunter.avoid_site = Fixture.SITE
		hunter.avoid_until = 600
		s.actors[1].next_think = 2000.0
		s.begin(false)
		check(s._try(source, call), "Legal call")
		source.next_think = 2000.0
		check(hunter.memory == Fixture.SITE and seeker.memory < 0, call + " reaches hunters only")
		var distance := s.scent_distance(hunter, source)
		s.advance(2)
		check(s.scent_distance(hunter, source) < distance, call + " acted on")
		audit(s, "LEGACY")
	var jobs := []
	jobs.resize(25)
	jobs.fill("Private")
	var crowd := setup(jobs)
	var caller: Dictionary = crowd.actors.back()
	caller.inside = true
	caller.zombie_skills.append_array(["feeding_groan", "bellow"])
	crowd.begin(false)
	caller.ap = 10
	check(crowd.cost(caller, "bellow") == 10 and Hunt.support_call(crowd, caller, 25) == "groan", "Keep a strike in reserve")
	caller.ap += 1
	check(Hunt.support_call(crowd, caller, 25) == "bellow", "Funded large call")
	check(crowd._try(caller, "bellow") and caller.ap == 1, "Pay actual Bellow cost")


func pressure() -> void:
	var s := setup()
	var z: Dictionary = s.actors[1]
	var b := s.current_block(z)
	s.set_barricade_strength(b, 10)
	s.begin(false)
	for i in Hunt.STALLED: Hunt.pounding(s, z, b, 10)
	check(Hunt.stalled(s, z, b), "Unchanged solitary pressure expires")
	check(s.save_to(SAVE) == OK, "Save pressure")
	var copy := setup()
	check(copy.load_from(SAVE).is_empty() and Hunt.stalled(copy, copy.actors[1], copy.blocks[b.id]), "Load pressure")
	s.advance(1)
	check(not s.commands.has("break"), "No further attack without evidence")
	s.set_barricade_strength(b, 9)
	check(Hunt.investigate(s, z, b), "Changed strength warrants reconsideration")
	s.set_barricade_strength(b, 0)
	b.doors = true
	z.zombie_skills.erase("memories")
	check(not Hunt.investigate(s, z, b), "Locked with no Memories")
	check(not Hunt.valid({"site":b.id, "attempts":99, "strength":9, "until":500}, {"blocks":s.blocks, "clock_step":s.clock_step}), "Reject malformed record")


func clinic() -> void:
	for schedule in ["LEGACY", "STRATEGIC"]:
		var s := setup()
		var z: Dictionary = s.actors[1]
		var b := s.current_block(z)
		b.type = "necrotech_lab"
		b.generator = true
		b.fuel_until = 1000
		z.human_skills = ["necro_employment"]
		z.zombie_skills.append("brain_rot")
		z.wants_revive = true
		z.original_human = true
		s.set_graffiti(s.blocks[b.id + 1], "Revive point", true)
		start(s, schedule)
		check(z.inside and not z.human and s.powered(b), schedule + " rot seeker enters powered lab")
		s.advance(10)
		check(s.trace.size() == 1 and z.wants_revive, "No sabotage or free conversion")
		audit(s, schedule)


func cold_reload() -> void:
	for busy in [false, true]:
		var s := setup(["Private"])
		var h: Dictionary = s.actors[1]
		var z: Dictionary = s.actors[2]
		z.inside = true
		var gun := s.item_kind(h, "pistol")
		gun.ammo = 0
		h.equipped = gun.uid
		s.begin(true, Vector3i.ZERO)
		s.advance(20)
		s.strategic.resolving = true
		check(s._try(h, "reload"), "Paid cold reload")
		s.strategic.resolving = false
		if busy: z.busy_until = s.now() + 10
		s.advance(3)
		check(gun.ammo == 5 and h.ap == 48 and s.item_kind(h, "pistol_clip").is_empty(), "Use loaded weapon after reload")
		check(z.ap == (50 if busy else 49), "Cooldown and reciprocal contact")
		audit(s, "STRATEGIC")


# Outside the ordinary strategic work window, one invited combatant must
# not get an uncontested hit simply because the opponent has no ticket.
func response(human: bool) -> void:
	var s := setup(["Firefighter"])
	var h: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	z.inside = true
	h.equipped = s.item_kind(h, "fire_axe").uid
	s.begin(true, Vector3i.ZERO)
	s.advance(20)
	s.strategic.resolving = true
	var actor: Dictionary = h if human else z
	check(s._try(actor, "attack", 2 if human else 1), "Opening attack")
	s.strategic.resolving = false
	check(actor.ap_session.primary == "local" and actor.ap_session.remaining == 1, "One local invitation")
	check(s.save_to(SAVE) == OK, "Save local invitation")
	var copy := setup()
	copy.configure_simulation_levels(Fixture.SimulationLevels.Mode.HYBRID, Vector3i.ZERO)
	check(copy.load_from(SAVE).is_empty(), "Reload local invitation")
	s.advance(3)
	copy.advance(3)
	check(s.trace.size() == 3 and s.trace[1][1] != s.trace[2][1], "Reciprocal initiative " + str(s.trace))
	check(copy.trace == s.trace.slice(1), "Replayed responders")
	s.advance(6)
	check(s.trace.size() == 3 and not h.has("ap_session") and not z.has("ap_session"), "No recursive invitation")
	audit(s, "STRATEGIC")
