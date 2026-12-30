extends "res://tests/npc_shelter_test.gd"

const Team = preload("res://scripts/npc_utility/cooperation.gd")
const Plans = preload("res://scripts/world_event_plans.gd")
const Collective = preload("res://scripts/collective_actions.gd")


func _initialize() -> void:
	for mode in ["legacy", "active", "neighbourhood", "strategic"]:
		_handoff(mode)
		_cover_before_rest(mode, false)
		_cover_before_rest(mode, true)
		_contact(mode)
		_escort(mode)
		_breach(mode)
	_limits()
	_emergency()
	_notice()
	_pair()
	print("B8 balance %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _handoff(mode: String) -> void:
	var s := _fixture(["Firefighter", "Medic"], 0)
	var a: Dictionary = s.actors[1]
	var medic: Dictionary = s.actors[2]
	medic.inventory.clear()
	medic.equipped = -1
	medic.busy_until = 10000
	s.give_item(a, "first_aid_kit") # Firefighter starts with one.
	var uid: int = s.item_kind(a, "first_aid_kit").uid
	_building(s, 8, "office", 10)
	_start(s, mode)
	s.advance(135 if mode == "strategic" else 20)
	_audit(s, mode)
	_check(s.commands.get("give") == 1 and s.trace[0][2] == "give" and s.trace[0][8] == 1,
		mode + " one paid transfer before discretionary work")
	_check(not s.item_by_uid(medic, uid).is_empty() and s.item_by_uid(a, uid).is_empty()
		and Team.Aid.kits(a) == 1 and Team.Aid.kits(medic) == 1, mode + " same kit changes hands, personal reserve preserved")


func _cover_before_rest(mode: String, shared: bool) -> void:
	var s := _fixture(["Firefighter", "Consumer"] if shared else ["Firefighter"], 0)
	var home := _building(s, 8, "office")
	var refuge := _building(s, 9, "hospital", 8)
	var a: Dictionary = s.actors[1]
	a.ap = 4
	if shared: s.actors[2].busy_until = 10000
	_start(s, mode)
	s.advance(140 if mode == "strategic" else 35)
	_audit(s, mode)
	_check(a.inside and s.current_block(a) == (home if shared else refuge), mode + " keep company or reach nearby wall")
	_check(s.commands.get("move", 0) == int(not shared) and s.commands.get("enter", 0) == int(not shared),
		mode + " no repeated exits at low AP")


func _contact(mode: String) -> void:
	var s := _fixture(["Firefighter"], 2)
	var street := _building(s, 8, "office")
	var refuge := _building(s, 9, "hospital", 8)
	var a: Dictionary = s.actors[1]
	a.ap = 11
	a.inside = false
	a.supply_goal = street.id
	for z in s.actors.slice(2): z.busy_until = 10000
	_start(s, mode)
	s.advance(135 if mode == "strategic" else 20)
	_audit(s, mode)
	_check(a.inside and s.current_block(a) == refuge and not s.commands.has("attack"),
		mode + " break contact on the return leg without fighting to exhaustion")


func _escort(mode: String) -> void:
	var s := _fixture(["Firefighter", "Consumer"], 1)
	var home := _building(s, 8, "office", 6)
	var a: Dictionary = s.actors[1]
	a.inside = false
	a.supply_goal = home.id
	a.equipped = s.item_kind(a, "fire_axe").uid
	for other in s.actors.slice(2):
		other.inside = false
		other.busy_until = 10000
	_start(s, mode)
	s.advance(122 if mode == "strategic" else 16)
	_audit(s, mode)
	_check(not s.trace.is_empty() and s.trace[0][2] == "attack" and s.trace[0][3] == 3,
		mode + " a funded fighter can cover an ally against a lone opponent")


func _breach(mode: String) -> void:
	var s := _fixture(["Firefighter"], 1)
	var refuge := _building(s, 9, "office", 6)
	var a: Dictionary = s.actors[1]
	a.ap = 4
	s.actors[2].inside = true
	s.actors[2].busy_until = 10000
	_start(s, mode)
	s.advance(140 if mode == "strategic" else 35)
	_audit(s, mode)
	_check(a.inside and s.current_block(a) == refuge and s.commands == {"move":1, "enter":1},
		mode + " escape the breached room without leaving and re-entering it")


func _emergency() -> void:
	var s := _fixture(["Firefighter", "Consumer"], 0)
	var a: Dictionary = s.actors[1]
	var t: Dictionary = s.actors[2]
	t.infected = true
	t.hp = 16
	s.give_item(a, "first_aid_kit")
	_start(s, "legacy")
	_check(Team.turn(s, a, s.current_block(a), [a, t]) and s.commands == {"heal":1}
		and not t.infected and t.hp > 16 and Team.Aid.kits(a) == 1, "Treat the patient instead of giving away a kit")


func _limits() -> void:
	var s := _fixture(["Firefighter", "Volunteer"], 0)
	var a: Dictionary = s.actors[1]
	var t: Dictionary = s.actors[2]
	t.inventory.clear()
	t.equipped = -1
	s.give_item(a, "toolbox")
	_start(s, "legacy")
	var room := s.occupants(s.current_block(a), true)
	t.inside = false
	_check(not Team.share(s, a, room), "Stale pool cannot send equipment through a door")
	t.inside = true
	for i in 10: s.give_item(t, "portable_generator")
	_check(not Team.share(s, a, room), "Capacity is authoritative")
	t.inventory.clear()
	a.ap = 8
	_check(not Team.share(s, a, room) and s.trace.is_empty(), "No gifts from the emergency reserve")
	a.ap = 9
	_check(Team.share(s, a, room) and a.ap == 8 and not s.item_kind(t, "toolbox").is_empty(), "Equip a builder")
	_check(not Team.share(s, t, room) and s.trace.size() == 1, "No reverse transfer of necessary gear")


func _notice() -> void:
	var s := _fixture(["Firefighter", "Firefighter"], 0)
	var home := _building(s, 8, "office")
	_building(s, 9, "factory")
	for a in s.actors.slice(1): a.next_trip = 0
	_start(s, "legacy")
	var supplies = s.npc_planner.supplies
	_check(supplies.pipe_trip(s, s.actors[1], home) and home.get("last_pipe_trip") == s.minute, "Real runner announced")
	_check(not supplies.pipe_trip(s, s.actors[2], home) and s.commands == {"leave":1}, "Second runner stays home")
	var copy := Fixture.new()
	copy.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	_check(s.save_to(SAVE) == OK and copy.load_from(SAVE).is_empty(), "Notice reloads with the trip")
	var saved: Dictionary = copy.blocks[home.id]
	_check(not copy.npc_planner.supplies.pipe_trip(copy, copy.actors[2], saved), "Reload cannot duplicate a runner")
	saved.last_pipe_trip = copy.minute - 60
	_check(copy.npc_planner.supplies.pipe_trip(copy, copy.actors[2], saved), "Expired notice does not block a replacement")


func _pair() -> void:
	var s := _fixture(["Volunteer", "Medic", "Firefighter", "Consumer"], 0)
	var lab := _building(s, 9, "necrotech_lab")
	_ruin(s, lab, 2)
	_start(s, "strategic")
	s.give_item(s.actors[3], "fuel_can")
	var pool := Collective.Pool.new()
	for a in s.actors.slice(1):
		a.next_think = s.now()
		pool.include(s, a)
	var ids: Array[int] = [1, 2, 3, 4]
	_check(Plans.work_party(s, ids, pool, Plans.Event.LAB, 1) == [1, 3], "Repair and fuel can travel together")
	_check(Plans.work_party(s, ids, pool, Plans.Event.RECLAIM, 1) == [1, 2], "Medic supports the mechanic")
	s.world_events.consider(s, s.blocks[Fixture.SITE], pool, Collective.Pool.new())
	var group = s.world_events.event_for(1)
	_check(group != null and group.objective == lab.id and group.participants == [1, 3]
		and s.world_events.event_for(2) == null, "Collective recruitment leaves colleagues at home")
	s.actors[1].ap = 8
	_check(Plans.work_party(s, ids, pool, Plans.Event.RECLAIM, 1).is_empty(), "No reclamation party without a funded lead")
