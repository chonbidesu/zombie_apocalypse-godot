extends SceneTree

const Sim = preload("res://scripts/simulation.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const SAVE := "user://active-npcs.json"
const OTHER := "user://active-npcs-copy.json"
const RADII := Vector3i(1, 1, 4)
const ROW := 5
const WIDTH := 30
const FAR := ROW * WIDTH + 20

class Probe extends Sim:
	var decisions := []
	var actions := []
	var idle := true
	var outside_turn := false

	func _npc_turn(a: Dictionary) -> int:
		outside_turn = outside_turn or not npc_in_detail(a)
		decisions.append([clock_step, a.id, a.ap])
		return 0 if idle else super._npc_turn(a)

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		actions.append([clock_step, a.id, command, target_id, data.duplicate(true)])
		super.execute(a, command, target_id, data)

var checks := 0
var failures := 0


func _initialize() -> void:
	_crossings()
	_crowd()
	_recovery()
	_revival()
	_movement()
	_calls()
	_continuation()
	print("Active NPCs: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok


func _at(a: Dictionary, x: int, inside := false) -> void:
	a.x = x
	a.y = ROW
	a.inside = inside


func _city(humans: int, zombies: int, player_x := 2, radii := RADII) -> Probe:
	var s := Probe.new()
	s.configure_simulation_levels(Levels.Mode.LEGACY)
	var error := s.start(23, "Private", {"mode":"random", "width":WIDTH, "height":14,
		"counts":{"hospital":8}, "forts":0, "malls":0, "zoos":0, "survivors":humans, "zombies":zombies})
	_check(error.is_empty(), "Controlled city starts " + error)
	for a: Dictionary in s.actors: _at(a, player_x if a.id == 0 else 20)
	s.reindex()
	s.configure_simulation_levels(Levels.Mode.HYBRID, radii)
	return s


func _audit(s: Probe) -> void:
	var seen := {}
	var valid := true
	for step in s.npc_schedule._buckets:
		for id in s.npc_schedule._buckets[step]:
			valid = valid and id > 0 and not seen.has(id) and step > s.clock_step and s.npc_schedule.due_step(id) == step
			seen[id] = step
	for a: Dictionary in s.actors:
		var expected := s._npc_due(a) if a.id > 0 and s.npc_in_detail(a) and not a.dormant else -1
		valid = valid and seen.get(a.id, -1) == expected and s.npc_schedule.due_step(a.id) == expected
	_check(valid and not s.outside_turn and s.population_errors().is_empty(), "Exactly one future ticket per active non-dormant NPC")


func _move(s: Probe, dx: int) -> void:
	_check(s.act("move", -1, {"dx":dx, "dy":0}).ok, "Legal crossing")


func _crossings() -> void:
	var s := _city(1, 2, 18)
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	var body: Dictionary = s.actors[3]
	s.give_item(a, "pistol")
	var gun: Dictionary = a.inventory.back()
	gun.ammo = 3
	a.equipped = gun.uid
	a.hp = 24
	a.ap = 17
	a.xp = 81
	a.infected = true
	a.zombie_skills = ["ankle_grab"]
	a.supply_goal = FAR + 2
	a.supply_kind = "first_aid_kit"
	a.npc_known_clinics = [FAR + 4]
	a.request_after["2"] = s.minute + 55
	s.add_trust(a, z, 30)
	s.claim_grasp(z, a)
	z.memory = FAR - 2
	z.memory_until = s.minute + 70
	var path := s.query_route(FAR, a.supply_goal)
	a.route = Array(path).slice(1)
	a.route_goal = a.supply_goal
	s.npc_planner.memory.remember(a.id, Vector2i(20, ROW), s.minute, PackedByteArray([1, 2, 3, 4, 5]))
	var records: Array = s.npc_planner.memory.save_records()
	for actor in [a, z]: s._schedule_npc(actor, s.clock_step + 250)
	var original := [a, z, body].duplicate(true)
	var next_uid := s.next_item_id
	_check(s.materialize_encounter(FAR).is_empty() and s.materialize_encounter(-1).is_empty(), "Inactive and invalid requests are inert")
	for i in 8:
		_move(s, 1)
		_check(s.materialize_encounter(FAR) == [1, 2, 3] and body.dormant, "Standing actors and dormant bodies resolve to stable IDs")
		_audit(s)
		s.advance_steps(10)
		_move(s, -1)
		s.wake_npc(a)
		_audit(s)
		s.advance_steps(10)
	_check([a, z, body] == original and is_same(a, s.actors[1]) and is_same(gun, s.item_by_uid(a, gun.uid))
		and s.next_item_id == next_uid, "Every field, item, UID, skill, goal, relationship and form survives eight round trips")
	_check(s.npc_planner.memory.save_records() == records and s.query_route(FAR, a.supply_goal) == path
		and s.route_cache.hits > 0, "Observation rows and valid navigation cache entries survive")
	_check(s.occupants(s.blocks[FAR]) == [a, z, body] and s._visible_human(z).id == 1, "Inactive actors remain ordered, visible targets")
	s.advance_steps(90)
	_check(s.decisions.is_empty(), "Cancelled tickets cannot fire at the former deadline")
	s.managed_queries.planner_mode = 1
	s.npc_plan_on_turn = false
	_check(s.begin_sleep().is_empty(), "Exercise stale tickets during recovery")
	for recovery in [true, false]:
		s.npc_full_recovery = recovery
		s._schedule_npc(a, s.clock_step + 1)
		s.npc_schedule.add(a.id, s.clock_step + 1) # deliberately stale external ticket
		s.advance_steps(1)
		_check(s.decisions.is_empty() and s.npc_cursor == 0 and not s.managed_queries.is_ready()
			and s.planning_batch.batches == 0, "Stale inactive ticket filtered before planning and cursor rotation")
	s.stop_rest()
	s.npc_full_recovery = true
	s.retain_simulation_detail(FAR, 3)
	s.advance_steps(1)
	_check(s.decisions.size() == 2, "Overdue actors take one turn each without replaying missed work")
	s.advance_steps(2)
	_audit(s)
	var old := s.simulation_levels
	s.configure_simulation_levels(Levels.Mode.LEGACY)
	_audit(s)
	old.activate_until(FAR, s.clock_step + 1)
	old.expire_activations(s.clock_step + 1)
	_audit(s)
	s.configure_simulation_levels(Levels.Mode.HYBRID)
	_audit(s)


func _crowd() -> void:
	var s := _city(96, 0, 19, Vector3i.ZERO)
	s.player().human = false
	s.advance(12)
	var start := s.clock_step
	_move(s, 1)
	for a: Dictionary in s.actors: s.wake_npc(a)
	_audit(s)
	s.advance_steps(Sim.NPC_SURVIVOR_REACTION_STEPS - 1)
	_check(s.decisions.is_empty(), "Arrival wakes respect the survivor reaction cooldown")
	s.advance_steps(4)
	_check(s.save_to(SAVE) == OK, "Save partway through a crowded activation")
	var loaded := Probe.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i.ZERO)
	if not _check(loaded.load_from(SAVE).is_empty(), "Reload staggered tickets"): return
	var before := s.decisions.size()
	for sim in [s, loaded]:
		sim.advance_steps(15)
		_audit(sim)
	var waves := {}
	var ids := {}
	for turn in s.decisions:
		waves[turn[0]] = waves.get(turn[0], 0) + 1
		ids[turn[1]] = true
	_check(waves.get(start + Sim.NPC_SURVIVOR_REACTION_STEPS, 0) > 0 and waves.values().max() <= Sim.ACTIVATIONS_PER_STEP
		and s.decisions.size() == 96 and ids.size() == 96, "No burst, duplicate or starvation after simultaneous recovery from the encounter delay")
	_check(s.decisions.slice(before) == loaded.decisions, "Remaining order and action steps survive a mid-wave save")


func _recovery() -> void:
	var s := _city(3, 1)
	# Place this suburb's next assessment after the detailed stand at 09:00.
	s.strategic.interval_minutes = 180
	var sleeper: Dictionary = s.actors[1]
	var exhausted: Dictionary = s.actors[2]
	var resting: Dictionary = s.actors[3]
	var down: Dictionary = s.actors[4]
	sleeper.ap = -1
	sleeper.inside = true
	exhausted.ap = 0
	resting.ap = 47
	s.reindex()
	s._reset_npc_runtime()
	s._begin_npc_recovery(resting)
	s.die(down, 5)
	var start := s.clock_step
	_check(sleeper.recovery_mode == "sleep" and exhausted.recovery_mode == "exhausted_rest"
		and resting.recovery_mode == "rest", "Original safety, debt and recovery modes")
	_audit(s)
	s.advance_steps(299)
	s.retain_simulation_detail(FAR, 1)
	for a in [sleeper, exhausted, resting]: s.wake_npc(a)
	_audit(s)
	s.advance_steps(1)
	_check(sleeper.ap == 1 and exhausted.ap == 1 and resting.ap == 48 and down.down and down.headshot == 5
		and s.decisions.is_empty(), "Expiry precedes a single AP grant and the standing deadline")
	_audit(s)
	s.advance_steps(299)
	s.retain_simulation_detail(FAR, 9000)
	for a in [sleeper, exhausted, resting]: s.wake_npc(a)
	_check(s.npc_schedule.due_step(1) == start + 26 * 300 and s.npc_schedule.due_step(2) == start + 20 * 300
		and s.npc_schedule.due_step(3) == start + 3 * 300, "No early wake across demotion or AP boundaries")
	s.idle = false
	s.advance_steps(2)
	_check(not down.down and down.ap == 35 and down.last_action == "stand", "Same downed actor pays the normal Headshot stand cost")
	s.idle = true
	s.advance_steps(start + 26 * 300 - s.clock_step)
	for expected in [[start + 900, 3, 50], [start + 6000, 2, 20], [start + 7800, 1, 50]]:
		var turns := s.decisions.filter(func(turn): return turn[1] == expected[1])
		_check(not turns.is_empty() and turns[0] == expected, "First decision at the original recovery threshold " + str(expected))
	_audit(s)
	s = _city(1, 0)
	exhausted = s.actors[1]
	exhausted.ap = 0
	s._begin_npc_recovery(exhausted)
	s.advance_steps(6300)
	_check(exhausted.ap == 21 and s.decisions.is_empty(), "Finished distant rest still accrues ordinary AP")
	s.retain_simulation_detail(FAR, 40)
	s.advance_steps(1)
	_check(s.decisions == [[s.clock_step, 1, 21]] and exhausted.recovery_mode == "", "Resume once with the banked AP")


func _revival() -> void:
	var s := _city(1, 2)
	var medic: Dictionary = s.actors[1]
	var patient: Dictionary = s.actors[2]
	medic.human_skills = ["lab_experience"]
	s.give_item(medic, "syringe")
	s.retain_simulation_detail(FAR, 3)
	if not _check(s._try(medic, "revive", 2), "Local utility action can inject an existing zombie"): return
	var ready: int = patient.ready_at * 10
	s.advance_steps(40)
	_check(s.population_registry.counts(FAR).revivifying == 1 and s.population_registry.counts(FAR).dormant == 1
		and s.npc_schedule.due_step(2) == -1, "Suspended treatment and dormant corpses remain distinct")
	s.retain_simulation_detail(FAR, 20)
	s.idle = false
	s.advance_steps(ready - s.clock_step - 1)
	_check(patient.down and patient.human and s.npc_schedule.due_step(2) == ready, "Re-entry cannot accelerate revival")
	s.advance_steps(1)
	_check(not patient.down and patient.human and patient.last_action == "stand" and patient.ap == 40
		and patient.hp == s.max_hp(patient) / 2 and s.actors[3].dormant, "The original actor stands at the treatment deadline")
	_audit(s)


func _movement() -> void:
	var s := _city(1, 1)
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	_at(a, 3)
	_at(z, 5)
	s.reindex()
	s._schedule_npc(a, s.clock_step + 4)
	s.resting = true
	s.managed_queries.planner_mode = 1
	s.managed_queries.begin(s)
	_check(s._visible_human(z).is_empty(), "Pre-move mirror has no local human")
	_check(s._try(a, "move", -1, {"dx":1, "dy":0}), "A regular move can leave detail")
	_check(not s.npc_in_detail(a) and s.npc_schedule.due_step(a.id) < 0 and s._visible_human(z).id == a.id,
		"The same ID is visible from the new block without retaining a turn")
	if ClassDB.class_exists("CSharpScript"):
		_check(s.managed_queries.planning_active and s.managed_queries.human_context(s, a).allies == 1, "Managed actor rows see the new location")
	s.resting = false
	s.advance_steps(5)
	a.route = [FAR]
	a.route_goal = FAR
	s.retain_simulation_detail(FAR - 16, 100)
	_check(s.npc_schedule.due_step(a.id) == s.clock_step + 5 and a.route.is_empty() and a.route_goal == FAR,
		"Stale first hop is discarded, destination retained and action cooldown honored")
	s.advance_steps(4)
	_check(s.decisions.is_empty(), "Neither the obsolete ticket nor activation bypasses busy time")
	s.advance_steps(1)
	_check(s.decisions == [[s.clock_step, a.id, 49]], "Single legal decision on cooldown completion")
	_audit(s)
	s = _city(2, 0, 2, Vector3i.ZERO)
	_at(s.actors[1], 2)
	_at(s.actors[2], 6)
	for x in [2, 6]: s.block_at(x, ROW).complex = "Linked wings"
	s.reindex()
	s.configure_simulation_levels(Levels.Mode.HYBRID)
	_move(s, 1)
	s.advance_steps(Sim.RECENT_VISIT_STEPS - 1)
	_check(s.npc_in_detail(s.actors[2]) and s.simulation_levels.level_at(ROW * WIDTH + 4) != Levels.Level.ACTIVE,
		"Recent visit retains exact connected footprint")
	_audit(s)
	s.advance_steps(1)
	_check(not s.npc_in_detail(s.actors[1]) and not s.npc_in_detail(s.actors[2]), "Visit expiry releases both wings")
	_audit(s)


func _calls() -> void:
	var s := _city(1, 4)
	var responder: Dictionary = s.actors[1]
	responder.job = "Firefighter"
	_at(responder, 7)
	var caller: Dictionary = s.actors[2]
	_at(caller, 2)
	caller.zombie_skills = ["feeding_groan"]
	var hunter: Dictionary = s.actors[3]
	var distant: Dictionary = s.actors[4]
	var corpse: Dictionary = s.actors[5]
	for z in [hunter, distant]:
		z.down = false
		z.dormant = false
		z.hp = 50
		z.next_think = s.now() + 12
	_at(hunter, 8)
	_at(distant, 9)
	_at(corpse, 8)
	s.reindex()
	if not _check(s._try(caller, "groan"), "Legal groan near player"): return
	_check(hunter.memory == s.current_block(caller).id and hunter.heard_call == "groan"
		and s.npc_in_detail(hunter) and s.npc_in_detail(responder) and responder.heard_call == "groan",
		"Zombie and eligible survivor hear a call across the boundary")
	_check(not s.npc_in_detail(distant) and distant.heard_call == "" and corpse.dormant and corpse.memory == -1,
		"Range and dormant-body restrictions remain intact")
	_audit(s)
	s.idle = false
	s.advance_steps(1)
	_check(hunter.x == 7 and s.npc_in_detail(hunter) and hunter.last_action == "move", "The original hunter begins a utility pursuit")
	_audit(s)
	s = _city(2, 1)
	var listener: Dictionary = s.actors[1]
	var remote: Dictionary = s.actors[2]
	_at(listener, 5)
	_at(remote, 6)
	var site := s.current_block(s.player())
	for a in [listener, remote]:
		s.give_item(a, "radio")
		a.inventory.back().frequency = site.frequency
	s.reindex()
	s.record_defense_call(site)
	_check(s.npc_in_detail(listener) and not s.npc_in_detail(remote) and s.heard_defense_call(remote).site == site.id,
		"Radio information retains global reach with only local response detail")
	_check(s.npc_planner._respond_to_radio(s, listener, s.current_block(listener), 0, 0)
		and listener.x == 4 and s.npc_in_detail(listener), "Radio pursuit retains the next otherwise inactive block")
	var tracker: Dictionary = s.actors[3]
	tracker.zombie_skills = ["scent_trail"]
	_at(tracker, 6)
	s.reindex()
	s.start_scent_trail(tracker, remote)
	_check(s.npc_in_detail(tracker) and s.scent_trail_target(tracker).id == remote.id, "Contact tracks an exact actor across the boundary")
	s.die(remote)
	_check(s.scent_trail_target(tracker).is_empty() and not s.scent_trackers.has(tracker.id), "Death clears the reverse scent link")
	_audit(s)
	s = _city(1, 1)
	remote = s.actors[1]
	tracker = s.actors[2]
	_at(remote, 7)
	_at(tracker, 3)
	tracker.zombie_skills = ["scent_trail"]
	s.reindex()
	s.start_scent_trail(tracker, remote)
	var goal := s.current_block(remote)
	var route := Array(s.query_route(s.current_block(tracker).id, goal.id))
	s.idle = false
	s._schedule_npc(tracker, s.clock_step + 1)
	s.advance_steps(1)
	_check(tracker.last_action == "move" and s.npc_in_detail(tracker)
		and s.current_block(tracker).id == route[1] and tracker.route == route.slice(2),
		"Mid-move activation keeps every remaining hop on a live scent pursuit")
	_audit(s)


func _continuation() -> void:
	var radii := Vector3i(1, 2, 4)
	var s := _city(3, 20, 18, radii)
	var far: Dictionary = s.actors[2]
	_at(far, 27)
	_at(s.actors[3], 25)
	for id in range(5, s.actors.size()): _at(s.actors[id], 28)
	s.clock_step = 14200
	s.minute = 1420
	far.ap = 0
	far.significance = 31
	s.reindex()
	s._reset_npc_runtime()
	_move(s, 1)
	s.advance_steps(10)
	_move(s, -1)
	s.retain_simulation_detail(FAR + 5, 140)
	s.npc_planner.memory.remember(far.id, Vector2i(25, ROW), s.minute, PackedByteArray([4, 2, 3, 1, 5]))
	# Load fills lazy description fields. Populate the uninterrupted control too.
	for site in s.blocks: s.ensure_descriptions(site)
	var loaded := Probe.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, radii)
	if not _check(s.save_to(SAVE) == OK and loaded.load_from(SAVE).is_empty(), "Current save round trip"): return
	_check(loaded.simulation_levels.save_history() == s.simulation_levels.save_history()
		and loaded.npc_in_detail(loaded.actors[1]) and loaded.npc_in_detail(loaded.actors[3])
		and not loaded.npc_in_detail(loaded.actors[2]), "Retained, timed and distant membership restored")
	_check(loaded.npc_planner.memory.save_records() == s.npc_planner.memory.save_records()
		and loaded.actors[2].recovery_mode == far.recovery_mode, "Inactive memories and recovery survive loading")
	_audit(loaded)
	for sim in [s, loaded]:
		sim.actions.clear()
		sim.decisions.clear()
		sim.idle = false
		sim.advance_steps(600)
		_audit(sim)
		_check(sim.population_registry.counts(FAR + 8).downed > 0, "Midnight stirs distant bodies without scheduling them")
		sim.retain_simulation_detail(FAR + 8, 150)
		sim.advance_steps(200)
		_audit(sim)
	_check(not s.actions.is_empty() and s.actions == loaded.actions and s.decisions == loaded.decisions and s.rng.state == loaded.rng.state,
		"Identical ordered decisions, commands and RNG through midnight and rematerialization")
	if not _check(s.save_to(SAVE) == OK and loaded.save_to(OTHER) == OK, "Save both continuations"): return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	# JSON parsing can change numeric formatting in world_config, e.g. 8 to 8.0.
	_check(data == JSON.parse_string(FileAccess.get_file_as_string(OTHER)), "Every saved value matches after continuation")
	var old_player := loaded.player()
	for bad in [null, {"timed":[], "retained":[-1]}, {"timed":[[0, s.clock_step]], "retained":[]},
			{"timed":[[FAR, s.clock_step + 10], [FAR, s.clock_step + 20]], "retained":[]}]:
		data.simulation_detail = bad
		_write(data)
		_check(not loaded.load_from(OTHER).is_empty() and is_same(old_player, loaded.player()), "Reject malformed history before replacing the city")
	data.version = 4
	data.erase("simulation_detail")
	_write(data)
	_check(loaded.load_from(OTHER).is_empty() and loaded.actors[2].significance == 31
		and loaded.simulation_levels.diagnostics().timed_activations == 0, "v4 keeps recorded significance and starts fresh membership")
	_audit(loaded)
	var legacy := Probe.new()
	legacy.configure_simulation_levels(Levels.Mode.LEGACY)
	_check(legacy.load_from(SAVE).is_empty() and legacy.simulation_levels == null, "LEGACY loads HYBRID and restores citywide tickets")
	_audit(legacy)


func _write(data: Dictionary) -> void:
	var file := FileAccess.open(OTHER, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()
