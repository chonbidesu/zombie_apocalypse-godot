extends "res://tests/survivor_opportunities.gd"
## Only the contents of a successful equipment search are scripted. The
## simulation owns every command, cooldown, cost, combat roll and movement.
const Combat = preload("res://scripts/npc_utility/combat_expedition.gd")
const SAVE := "user://b3-sortie.json"
const FIREFIGHTER_STRIKES := 7 # B10, seed 23, actor 1
var checks := 0
var failures := 0


class Store extends Fixture:
	var stock := ""

	func roll_search(b: Dictionary, a: Dictionary = {}, store: String = "") -> String:
		if stock.is_empty(): return super.roll_search(b,a,store)
		assert(item_search_chance(b, stock, a, store) > 0)
		return stock


func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	return ok


func _initialize() -> void:
	for schedule in ["LEGACY", "ACTIVE", "NEIGHBOURHOOD", "STRATEGIC"]:
		for distance in [0, 1]: outing(schedule, distance)
		prepare_weapon(schedule)
		equipment(schedule)
		resupply(schedule)
		last_round(schedule)
		live_contact(schedule)
		for change in ["missing", "replacement", "crowd", "blocked", "injured", "infected", "disarmed", "marker"]:
			interrupt(schedule, change)
		for reason in ["crowd", "reserve", "blocked", "marker", "distant", "inside"]:
			decline(schedule, reason)
		continuation(schedule)
	choice()
	handoff()
	print("B3 combat expeditions %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func setup(job := "Firefighter", zombies := 1, kind := "hospital") -> Store:
	var s := Store.new()
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	s.setup(23, [job], zombies, kind)
	var a: Dictionary = s.actors[1]
	a.next_think = 481.0
	a.next_trip = 2000
	a.prefers_undead = false
	for id in range(2, s.actors.size()):
		var z: Dictionary = s.actors[id]
		z.wants_revive = false
		z.busy_until = 2000.0
		z.next_think = 2000.0
	return s


func begin(s: Store, schedule: String) -> void:
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	s.advance(120 if schedule == "STRATEGIC" else (15 if schedule == "NEIGHBOURHOOD" else 1))


func until(s: Store, command: String) -> bool:
	for step in 400:
		if s.commands.has(command): return true
		s.advance_steps(1)
	return check(false, "Expected " + command + " in " + str(s.trace))


func audit(s: Store, schedule: String) -> void:
	check(not s.illegal and s.population_errors().is_empty(), schedule + " legal and conserved")
	if schedule in ["NEIGHBOURHOOD", "STRATEGIC"]: check(s.turns == 0, "No detailed planning")


func outing(schedule: String, distance: int) -> void:
	var s := setup()
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	z.x += distance
	begin(s, schedule)
	if not check(Combat.active(a) and not a.inside, "Starts " + schedule + str(s.trace)): return
	check(a.ap_session.target == z.id and a.ap_session.safe_site == a.home and a.ap_session.return_ap == distance + 1, "Observed lead and return")
	if not until(s, "enter"): return
	var hits: int = 50 - z.hp
	check(s.commands.get("attack", 0) == FIREFIGHTER_STRIKES and s.commands.get("move", 0) == distance * 2, "Bounded attacks " + str(s.trace))
	check(a.xp == hits and hits % 3 == 0 and s.weapon_for_action(a).kind == "fire_axe", "Real axe XP")
	check(a.inside and s.current_block(a).id == a.home and a.ap >= 8 and not a.has("ap_session"), "Closed outing")
	check(s.spent == 2 + distance * 2 + FIREFIGHTER_STRIKES and s.sessions.arrivals.due_step(1) < 0, "Paid both legs")
	audit(s, schedule)
	var tight := setup()
	a = tight.actors[1]
	tight.actors[2].x += distance
	a.ap = 11 + 2 * distance - (4 if schedule == "STRATEGIC" else 0)
	begin(tight, schedule)
	if until(tight, "enter"):
		check(tight.commands.get("attack") == 1 and a.ap == 8, "Only one funded swing " + str(tight.trace))
	audit(tight, schedule)


func prepare_weapon(schedule: String) -> void:
	var s := setup("Private")
	var a: Dictionary = s.actors[1]
	var gun := s.item_kind(a, "pistol")
	gun.ammo = 0
	a.equipped = -1
	begin(s, schedule)
	if not until(s, "enter"): return
	check(s.trace[0][2] == "equip" and s.trace[1][2] == "reload" and s.trace[1][5] and s.trace[2][2] == "leave", "Ready indoors " + str(s.trace))
	check(s.item_kind(a, "pistol_clip").is_empty() and gun.ammo == 0 and s.commands.get("attack") == 6, "One magazine, no unarmed follow-up")
	check(s.spent == 9 and a.inside, "Reload, outing and return charged")
	audit(s, schedule)


func equipment(schedule: String) -> void:
	for kind in ["fire_axe", "pistol_clip"]:
		var axe: bool = kind == "fire_axe"
		var s := setup("Firefighter" if axe else "Private", 1, "fire_station" if axe else "police_department")
		s.stock = kind
		var a: Dictionary = s.actors[1]
		var z: Dictionary = s.actors[2]
		z.x += 1
		if axe:
			s.consume(a, s.item_kind(a, kind))
			s.give_item(a, "baseball_bat")
		else:
			z.x += 1
			s.consume(a, s.item_kind(a, kind))
		begin(s, schedule)
		if axe:
			if not until(s, "attack"): continue
			check(s.commands.get("search") == 1 and s.trace[-1][2] == "attack" and s.weapon_for_action(a).kind == kind, "Found and used axe " + str(s.trace))
		else:
			s.advance(12)
			check(s.commands.get("search") == 2 and a.inventory.filter(func(item): return item.kind == kind).size() == 2, "Accumulate two real clips " + str(s.trace))
		audit(s, schedule)


func resupply(schedule: String) -> void:
	var s := setup("Firefighter", 0)
	var a: Dictionary = s.actors[1]
	s.consume(a, s.item_kind(a, "fire_axe"))
	s.stock = "fire_axe"
	a.next_trip = s.minute
	var station: Dictionary = s.blocks[a.home + 1]
	station.type = "fire_station"
	s.initialize_block(station)
	begin(s, schedule)
	if not until(s, "search"): return
	check(s.trace[-1][4] == station.id and a.inside and a.ap_session.searches == 1, "Local equipment source")
	if schedule == "STRATEGIC":
		# Entry at minute 138 closes the trip outside the work window.
		s.advance(9)
		check(a.inside and s.current_block(a).id == a.home and not a.has("ap_session"), "Trip ends on return")
		s.advance(102)
	if not until(s, "equip"): return
	check(a.inside and s.current_block(a).id == a.home and s.weapon_for_action(a).kind == s.stock,
		"Equipped after a real trip " + str(s.trace))
	check(s.spent == 7 and not a.has("ap_session"), "Both legs and search paid")
	audit(s, schedule)


func last_round(schedule: String) -> void:
	var s := setup("Private")
	var a: Dictionary = s.actors[1]
	var gun := s.item_kind(a, "pistol")
	gun.ammo = 1
	begin(s, schedule)
	if not until(s, "enter"): return
	check(s.commands.get("attack") == 1 and not s.commands.has("reload") and gun.ammo == 0, "Leave when empty")
	if not until(s, "reload"): return
	check(a.inside and gun.ammo == 6 and s.item_kind(a, "pistol_clip").is_empty(), "Reload under cover")
	audit(s, schedule)


func live_contact(schedule: String) -> void:
	var s := setup()
	var z: Dictionary = s.actors[2]
	z.busy_until = 0
	z.next_think = 482.0
	z.prefers_undead = true
	s.set_barricade_strength(s.blocks[Fixture.SITE], 10)
	begin(s, schedule)
	s.advance(45)
	check(s.trace.any(func(row): return row[1] == z.id and row[2] in ["attack", "break"]), "Live zombie can respond")
	check(s.trace.any(func(row): return row[1] == 1 and row[2] == "enter" and row[8] == 1), "Withdraw under fire " + str(s.trace))
	audit(s, schedule)


func handoff() -> void:
	var s := setup()
	s.actors[2].x += 1
	begin(s, "STRATEGIC")
	if not until(s, "move"): return
	var a: Dictionary = s.actors[1]
	s.retain_simulation_detail(s.current_block(a).id, 40)
	check(s.sessions.arrivals.due_step(1) == -1 and Combat.active(a), "Promotion adopts the observed lead")
	if not until(s, "enter"): return
	check(s.turns > 0 and s.strategic.actions > 2 and s.commands.get("attack") == FIREFIGHTER_STRIKES and not s.illegal,
		"Promotion and demotion keep one strike limit " + str(s.trace))
	check(s.population_errors().is_empty() and not Combat.active(a), "No duplicate work after handoff")


func relocate(s: Store, z: Dictionary, x: int) -> void:
	var before: int = s.current_block(z).id
	z.x = x
	s._relocate(z, before, s.current_block(z).id)


func interrupt(schedule: String, change: String) -> void:
	var s := setup("Firefighter", 2)
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	var other: Dictionary = s.actors[3]
	other.x += 4
	var alternate: Dictionary = s.blocks[a.home + 1]
	alternate.type = "hospital"
	s.initialize_block(alternate)
	begin(s, schedule)
	if not check(Combat.active(a), "Started before " + change): return
	match change:
		"missing": relocate(s, z, a.x + 3)
		"replacement":
			relocate(s, z, a.x + 3)
			relocate(s, other, a.x)
		"crowd": relocate(s, other, a.x)
		"blocked": s.set_barricade_strength(s.blocks[a.home], 21)
		"injured": a.hp = 32
		"infected": a.infected = true
		"disarmed": s.consume(a, s.weapon_for_action(a))
		"marker": s.set_graffiti(s.current_block(a), "Revive point", true)
	if until(s, "enter"):
		check(a.inside and not s.commands.has("attack"), "Abort " + change + str(s.trace))
		if change == "blocked": check(s.current_block(a).id != a.home, "Changed entrance")
	audit(s, schedule)


func decline(schedule: String, reason: String) -> void:
	var s := setup("Firefighter", 2 if reason == "crowd" else 1)
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	match reason:
		"reserve": a.ap = 6 if schedule == "STRATEGIC" else 10
		"blocked": s.set_barricade_strength(s.blocks[a.home], 21)
		"marker":
			s.set_graffiti(s.current_block(a), "Revive point", true)
			z.wants_revive = true
		"distant": z.x += 2
		"inside":
			z.x += 1
			z.inside = true
	begin(s, schedule)
	check(a.inside and not Combat.active(a) and not s.commands.has("attack"), schedule + " declines " + reason + str(s.trace))
	audit(s, schedule)


func continuation(schedule: String) -> void:
	var s := setup()
	s.actors[2].x += 1
	begin(s, schedule)
	if not until(s, "attack"): return
	check(s.save_to(SAVE) == OK, "Save in combat")
	var loaded := Store.new()
	loaded.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	loaded.configure_simulation_levels(Fixture.SimulationLevels.Mode.LEGACY if schedule == "LEGACY" else Fixture.SimulationLevels.Mode.HYBRID, SCHEDULES[schedule])
	if not check(loaded.load_from(SAVE).is_empty(), "Load combat"): return
	check(loaded.actors[1].ap_session == s.actors[1].ap_session, "Same target and deadlines")
	s.trace.clear()
	s.advance(24)
	loaded.deadline_aware = false
	loaded.advance(24)
	check(s.trace == loaded.trace and s.rng.state == loaded.rng.state and s.actors == loaded.actors, "Deterministic combat " + schedule)
	audit(loaded, schedule)


func choice() -> void:
	var s := setup()
	var a: Dictionary = s.actors[1]
	s.give_item(a, "pistol")
	var gun := s.item_kind(a, "pistol")
	check(s.AI.best_weapon(s, a, {}).kind == "fire_axe", "Prefer trained axe")
	a.human_skills.append("firearms")
	check(s.AI.best_weapon(s, a, {}).kind == "pistol", "Prefer loaded trained pistol")
	gun.ammo = 0
	check(s.AI.best_weapon(s, a, {}).kind == "fire_axe", "Empty without ammo")
	s.give_item(a, "pistol_clip")
	check(s.AI.best_weapon(s, a, {}).kind == "pistol", "Amortize clip cost")
