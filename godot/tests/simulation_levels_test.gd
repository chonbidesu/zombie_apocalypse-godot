extends SceneTree

const Sim = preload("res://scripts/simulation.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const LEGACY_SAVE := "user://stage1-legacy.json"
const HYBRID_SAVE := "user://stage1-hybrid.json"

class RecordingSim extends Sim:
	var actions := PackedStringArray()

	func execute(actor: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		actions.append(JSON.stringify([clock_step, actor.id, command, target_id, data]))
		super.execute(actor, command, target_id, data)

var _checks: int
var _failures: int


func _initialize() -> void:
	_test_movement()
	_test_complexes()
	_test_worlds()
	_test_seeded_replay()
	print("Simulation levels: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _test_movement() -> void:
	var size := Vector2i(40, 26)
	var centre := Vector2i(12, 12)
	var manager := Levels.new(_grid(size), size, Vector3i(3, 5, 10), centre)
	var visited := PackedByteArray()
	visited.resize(size.x * size.y)
	visited.fill(Levels.Level.STRATEGIC)
	for cell: Vector2i in [centre, Vector2i(13, 13), centre, Vector2i(11, 11), centre,
			Vector2i(0, 0), Vector2i(1, 0), Vector2i(39, 0), Vector2i(39, 25),
			Vector2i(0, 25), Vector2i(0, 24), Vector2i(12, 12)]:
		manager.move_player(cell)
		_check_grid(manager, size, cell, visited)

	var site := 12 * size.x + 16
	_check(manager.level_at(site) == Levels.Level.NEIGHBOURHOOD, "Distance four starts in the neighbourhood")
	manager.move_player(Vector2i(13, 12))
	_check(manager.level_at(site) == Levels.Level.ACTIVE, "Distance three promotes")
	var before := manager.diagnostics()
	manager.move_player(centre)
	_check(manager.diagnostics().blocks_evaluated - before.blocks_evaluated <= 60,
		"One cardinal move evaluates boundary strips instead of the full map")
	for i in 4:
		manager.move_player(Vector2i(11, 12))
		manager.move_player(Vector2i(13, 12))
		_check(manager.level_at(site) == Levels.Level.ACTIVE, "Repeated crossing retains the promoted block")
	manager.move_player(Vector2i(10, 12))
	_check(manager.level_at(site) == Levels.Level.NEIGHBOURHOOD, "Distance six demotes")
	manager.move_player(Vector2i(11, 12))
	_check(manager.level_at(site) == Levels.Level.NEIGHBOURHOOD, "Distance five alone cannot promote")

	var custom := Levels.new(_grid(size), size, Vector3i(1, 2, 4), Vector2i.ZERO)
	_check(custom.level_at(size.x + 1) == Levels.Level.ACTIVE
		and custom.level_at(size.x * 4 + 4) == Levels.Level.NEIGHBOURHOOD
		and custom.level_at(size.x * 5) == Levels.Level.STRATEGIC, "Custom radii use clipped Chebyshev squares")


func _check_grid(manager: Levels, size: Vector2i, centre: Vector2i, old_levels: PackedByteArray) -> void:
	var counts := [0, 0, 0]
	var matches := true
	for y in size.y:
		for x in size.x:
			var site := y * size.x + x
			var distance := maxi(absi(x - centre.x), absi(y - centre.y))
			var active := distance <= 3 or (old_levels[site] == Levels.Level.ACTIVE and distance <= 5)
			var expected := Levels.Level.ACTIVE if active else (Levels.Level.NEIGHBOURHOOD if distance <= 10 else Levels.Level.STRATEGIC)
			matches = matches and manager.level_at(site) == expected
			counts[expected] += 1
			old_levels[site] = expected
	var stats := manager.diagnostics()
	_check(matches and counts == [stats.active, stats.neighbourhood, stats.strategic],
		"All blocks and counters match an independent grid calculation at %s" % str(centre))


func _test_complexes() -> void:
	var size := Vector2i(25, 14)
	var blocks := _grid(size)
	var first := 3 * size.x + 3
	var far_end := 4 * size.x + 7
	var gap := 4 * size.x + 6
	for site in [first, first + 1, first + 2, first + 3, first + 4, far_end]:
		blocks[site].complex = "Irregular complex"
	var manager := Levels.new(blocks, size, Vector3i(3, 5, 10), Vector2i(0, 3))
	_check(manager.level_at(far_end) == Levels.Level.ACTIVE and manager.level_at(gap) == Levels.Level.NEIGHBOURHOOD,
		"A radial source activates the full footprint and excludes gaps in its bounds")
	manager.move_player(Vector2i(0, 8))
	_check(manager.level_at(far_end) == Levels.Level.ACTIVE, "The footprint retains a hysteretic radial source")
	manager.move_player(Vector2i(0, 9))
	_check(manager.level_at(far_end) == Levels.Level.NEIGHBOURHOOD, "Complex activation cannot retain itself")
	manager.move_player(Vector2i(24, 13))
	manager.activate_until(far_end, 20)
	manager.activate_until(first, 25)
	manager.activate_until(far_end, 30)
	manager.activate_until(far_end, 22)
	manager.expire_activations(25)
	_check(manager.level_at(first) == Levels.Level.ACTIVE and manager.diagnostics().timed_activations == 1
		and manager.next_expiry_step == 30, "Overlapping requests retain the complex through the latest expiry")
	manager.expire_activations(30)
	_check(manager.level_at(first) == Levels.Level.STRATEGIC and manager.diagnostics().active_complexes == 0,
		"Expiry restores the level at the current distance")


func _test_worlds() -> void:
	var sim := Sim.new()
	sim.configure_simulation_levels(Levels.Mode.HYBRID)
	if not _check(sim.start(4815, "Private", {"mode":"malton", "survivors":2, "zombies":2}).is_empty(),
			"Original Malton starts in HYBRID"): return
	var fort_id: int = sim.block_at(84, 89).id
	_place_player(sim, Vector2i(80, 89))
	_check(sim.simulation_levels.level_at(fort_id) == Levels.Level.NEIGHBOURHOOD,
		"The fort starts outside the active radius")
	_check(_move(sim, Vector2i(1, 0)), "Player moves towards Fort Perryn")
	_check(sim.simulation_levels.level_at(sim.block_at(86, 91).id) == Levels.Level.ACTIVE,
		"A legal move promotes the full Original Malton fort")
	_place_player(sim, Vector2i(84, 89))
	var body: Dictionary = sim.actors.back()
	body.x = 84
	body.y = 89
	body.down = true
	body.inside = false
	sim.reindex()
	var updates := int(sim.simulation_levels.diagnostics().movement_updates)
	var gate := sim.fort_gatehouse("Fort Perryn")
	_check(sim.act("dump", body.id).ok and sim.current_block(sim.player()).id == gate.id
		and sim.simulation_levels.diagnostics().movement_updates == updates + 1,
		"Fort corpse disposal tracks the player's relocation and ignores the body's relocation")
	_place_player(sim, Vector2i(99, 99))
	var corner := sim.simulation_levels.diagnostics()
	_check(not _move(sim, Vector2i(1, 0)) and sim.simulation_levels.diagnostics() == corner
		and corner.active + corner.neighbourhood + corner.strategic == 10000, "A rejected corner move leaves coverage intact")
	_check(not sim.start(2, "Private", {"mode":"random", "width":1}).is_empty()
		and sim.simulation_levels.diagnostics() == corner, "A failed start preserves classification")
	if not _check(sim.save_to(HYBRID_SAVE) == OK, "Original Malton saves"): return
	if not _check(sim.load_from(HYBRID_SAVE).is_empty(), "Original Malton reloads"): return
	_check(sim.width == 100 and sim.height == 100 and sim.simulation_levels.level_at(9999) == Levels.Level.ACTIVE
		and sim.simulation_levels.diagnostics().movement_updates == 0, "Load rebuilds membership at the saved corner")

	var config := _random_config()
	if not _check(sim.start(23, "Private", config).is_empty(), "A rectangular world replaces Original Malton"): return
	_place_player(sim, Vector2i.ZERO)
	_check(sim.width == 35 and sim.height == 22 and sim.simulation_levels.level_at(0) == Levels.Level.ACTIVE
		and sim.simulation_levels.level_at(769) == Levels.Level.STRATEGIC, "Restart rebuilds the rectangular index")
	sim.npc_schedule.clear()
	var far := 769
	var survivor: Dictionary = sim.actors[1]
	var zombie: Dictionary = sim.actors[int(config.survivors) + 1]
	for actor in [survivor, zombie]:
		actor.x = 34
		actor.y = 21
		actor.inside = false
		actor.busy_until = 0.0
	sim.reindex()
	if not _check(sim.reason(zombie, "attack", survivor.id).is_empty(), "Remote combat fixture is legal"): return
	sim.execute(zombie, "attack", survivor.id)
	sim.npc_schedule.clear()
	_check(sim.simulation_levels.level_at(far) == Levels.Level.ACTIVE, "An NPC attack activates its remote block")
	sim.advance_steps(30)
	if not _check(sim.reason(zombie, "attack", survivor.id).is_empty(), "The attacker can repeat the attack"): return
	sim.execute(zombie, "attack", survivor.id)
	sim.npc_schedule.clear()
	sim.advance_steps(Sim.COMBAT_DETAIL_STEPS - 1)
	_check(sim.simulation_levels.level_at(far) == Levels.Level.ACTIVE, "A repeated attack extends the combat deadline")
	sim.advance_steps(1)
	_check(sim.simulation_levels.level_at(far) == Levels.Level.STRATEGIC, "Clock expiry releases the remote block")
	var quiet := sim.simulation_levels.diagnostics()
	sim.advance_steps(300)
	_check(sim.simulation_levels.diagnostics() == quiet, "Idle clock steps perform no classification work")
	sim.retain_simulation_detail(far, 100)
	if not _check(sim.save_to(HYBRID_SAVE) == OK and sim.load_from(HYBRID_SAVE).is_empty(), "Rectangular world round-trips"): return
	_check(sim.simulation_levels.level_at(0) == Levels.Level.ACTIVE
		and sim.simulation_levels.level_at(far) == Levels.Level.ACTIVE
		and sim.simulation_levels.next_expiry_step == sim.clock_step + 100, "Load preserves the activation deadline")
	sim.configure_simulation_levels(Levels.Mode.LEGACY)
	_check(sim.simulation_levels == null, "Switching to LEGACY bypasses classification")
	sim.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i(0, 1, 2))
	_check(sim.simulation_levels.level_at(1) == Levels.Level.NEIGHBOURHOOD, "HYBRID can be configured on a live world")


func _test_seeded_replay() -> void:
	var config := _random_config()
	for seed in [4815, 23]:
		var legacy := RecordingSim.new()
		legacy.configure_simulation_levels(Levels.Mode.LEGACY)
		var hybrid := RecordingSim.new()
		# Full coverage isolates the scheduling machinery from intentional distant freezing.
		hybrid.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i(35, 35, 35))
		for sim in [legacy, hybrid]:
			if not _check(sim.start(seed, "Private", config).is_empty(), "Seed %d starts" % seed): return
			_place_player(sim, Vector2i(12, 10))
			for step: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 0)]:
				if not _check(_move(sim, step), "Seeded input succeeds"): return
				sim.advance_steps(10)
			sim.advance_steps(14400 - 40)
		_check(hybrid.simulation_levels.diagnostics().movement_updates == 5, "Replay exercises incremental updates")
		_check(not legacy.actions.is_empty() and legacy.actions == hybrid.actions,
			"Seed %d matches the full ordered action stream across midnight" % seed)
		if not _check(legacy.save_to(LEGACY_SAVE) == OK and hybrid.save_to(HYBRID_SAVE) == OK, "Save both modes"): return
		var reference: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LEGACY_SAVE))
		var actual: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HYBRID_SAVE))
		actual.simulation_detail = {}
		_check(reference == actual, "Seed %d matches all state except HYBRID activation history" % seed)
		_check(hybrid.load_from(LEGACY_SAVE).is_empty()
			and hybrid.simulation_levels.level_at(hybrid.current_block(hybrid.player()).id) == Levels.Level.ACTIVE,
			"HYBRID loads the LEGACY save and classifies the saved position")


func _grid(size: Vector2i) -> Array:
	var result := []
	for id in size.x * size.y: result.append({"id": id})
	return result


func _random_config() -> Dictionary:
	return {"mode":"random", "width":35, "height":22, "counts":{"hospital":12},
		"malls":0, "forts":0, "zoos":0, "survivors":24, "zombies":36}


func _place_player(sim: Sim, cell: Vector2i) -> void:
	var p := sim.player()
	p.x = cell.x
	p.y = cell.y
	p.inside = false
	p.busy_until = 0.0
	sim.reindex()


func _move(sim: Sim, step: Vector2i) -> bool:
	return sim.act("move", -1, {"dx":step.x, "dy":step.y}).ok


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		push_error(message)
	return condition
