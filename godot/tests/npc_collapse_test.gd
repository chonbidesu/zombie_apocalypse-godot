extends "res://tests/npc_shelter_test.gd"
## A breached building, no visible refuge and enough reserve to get clear.
const Team = preload("res://scripts/npc_utility/cooperation.gd")


func _initialize() -> void:
	for mode in ["legacy", "active", "neighbourhood", "strategic"]:
		_escape(mode)
		_cornered(mode)
		_overnight(mode)
		_service(mode)
	_reserve()
	print("B9 follow-up %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _breached(count: int) -> Fixture:
	var s := _fixture(["Firefighter"], count)
	s.actors[1].ap = 8
	s.actors[1].equipped = s.item_kind(s.actors[1], "fire_axe").uid
	for z in s.actors.slice(2):
		z.inside = true
		z.busy_until = 10000
	return s


func _escape(mode: String) -> void:
	var s := _breached(2)
	var a: Dictionary = s.actors[1]
	var home := s.current_block(a)
	var z: Dictionary = s.actors[2]
	z.inside = false
	z.x -= 1
	z.y -= 1
	# The entrance is two blocks north. It first becomes visible on the street.
	var cover := s.block_at(8, 3)
	cover.type = "office"
	s.initialize_block(cover)
	cover.doors = true
	s.set_barricade_strength(cover, 6)
	# Four AP accrue before the first strategic invitation.
	if mode == "strategic": a.ap = 4
	_start(s, mode)
	_check(not s.npc_site_visible(a, cover) and AI.local_refuge(s, a, home).is_empty(), mode + " no known entrance")
	s.advance(300 if mode == "strategic" else 75)
	_audit(s, mode)
	_check(a.inside and s.current_block(a) == cover, mode + " found cover before recovery " + str(s.trace))
	_check(s.commands == {"move":2, "enter":1} and s.trace[1][4] == s.block_at(8, 4).id,
		mode + " bypassed occupied street and paid for both moves and entry")


func _cornered(mode: String) -> void:
	var s := _breached(9)
	var a: Dictionary = s.actors[1]
	var index := 3
	for site in s.npc_local_sites(a):
		if site == s.current_block(a): continue
		var z: Dictionary = s.actors[index]
		z.x = site.x
		z.y = site.y
		z.inside = false
		index += 1
	if mode == "strategic": a.ap = 4
	_start(s, mode)
	s.advance(250 if mode == "strategic" else 35)
	_audit(s, mode)
	_check(s.commands.is_empty() and a.inside and s.npc_is_offline(a), mode + " no free escape when surrounded")


func _reserve() -> void:
	var s := _breached(1)
	var a: Dictionary = s.actors[1]
	_start(s, "legacy")
	var room := s.current_block(a)
	var people := s.occupants(room, true)
	a.ap = 30
	_check(not Team.turn(s, a, room, people), "Funded defence still reaches combat")
	a.ap = 8
	s.actors[2].wants_revive = true
	_check(not Team.turn(s, a, room, people) and a.inside, "A lone patient does not trigger emergency flight")
	s.actors[2].wants_revive = false
	a.ap = 0
	_check(not Team.turn(s, a, room, people) and s.commands.is_empty(), "No movement on credit")


func _overnight(mode: String) -> void:
	var s := _fixture(["Volunteer"], 0)
	var home := _building(s, 8, "office", 6)
	var a: Dictionary = s.actors[1]
	a.ap = 4 if mode == "strategic" else 8
	_start(s, mode)
	s.advance(140 if mode == "strategic" else 25)
	_audit(s, mode)
	_check(s.commands.get("barricade", 0) > 0 and a.ap >= 3 and s.barricade_strength(home) <= Shelter.VSB,
		mode + " spend spare AP at the overnight stop without closing the entrance")


func _service(mode: String) -> void:
	var s := _fixture(["Volunteer"], 2)
	var home := _building(s, 8, "office", 10)
	var hospital := _building(s, 9, "hospital")
	var a: Dictionary = s.actors[1]
	_ruin(s, hospital, 4)
	for z in s.actors.slice(2):
		z.x = 9
		z.y = 4
		z.busy_until = 10000
	_start(s, mode)
	_check(Shelter.reclaim_target(s, a, home).is_empty(), mode + " no approach past two attackers")
	s.actors[3].x = 14
	s.reindex()
	a.ap = 21
	_check(Shelter.reclaim_target(s, a, home).is_empty(), mode + " keep a larger margin with a passing zombie")
	a.ap = 50
	s.advance(720)
	_audit(s, mode)
	_check(hospital.ruin == 0 and hospital.barricade and s.trace.any(func(e): return e[2] == "repair" and e[8] == 5),
		mode + " use a toolbox at visible hospital without needing a generator " + str(s.commands))
