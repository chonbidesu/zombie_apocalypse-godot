extends "res://scripts/simulation.gd"

const SITE := 88
const RADII := Vector3i(0, 0, 15)
var turns := 0
var trace := []
var spent := 0
var commands := {}
var illegal := false
var last_commit := {}


func _npc_turn(a: Dictionary) -> int:
	turns += 1
	return super._npc_turn(a)


func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
	var before := current_block(a)
	var price := cost(a, command, target_id, data)
	illegal = illegal or not reason(a, command, target_id, data).is_empty() or a.ap < price
	illegal = illegal or last_commit.get(a.id, -10) + 10 > clock_step
	last_commit[a.id] = clock_step
	trace.append([clock_step, a.id, command, target_id, before.id, a.inside,
		barricade_strength(before), doors_closed(before), price])
	spent += price
	commands[command] = commands.get(command, 0) + 1
	super.execute(a, command, target_id, data)


func setup(seed_value: int, jobs: Array, zombies: int, kind: String) -> void:
	configure_simulation_levels(SimulationLevels.Mode.LEGACY)
	var error := start(seed_value, "Private", {"mode":"random", "width":16, "height":16,
		"counts":{}, "malls":0, "forts":0, "zoos":0, "survivors":jobs.size(), "zombies":zombies})
	assert(error.is_empty())
	var b: Dictionary = blocks[SITE]
	b.type = kind
	b.doors = has_doors(b)
	initialize_block(b)
	for a: Dictionary in actors:
		a.x = 0 if a.id == 0 else b.x
		a.y = 0 if a.id == 0 else b.y
		a.inside = a.id != 0 and a.human and is_building(b)
		if a.id == 0: continue
		a.home = SITE
		a.down = false
		a.dormant = false
		a.hp = 50
		a.inventory.clear()
		a.equipped = -1
		if a.human:
			a.job = jobs[a.id - 1]
			_setup_player(a, a.job)
		else:
			a.next_think = now() + rng.randf_range(1.0, 8.0)
			a.zombie_skills = ["vigour_mortis", "memories", "ransack", "death_grip"]
	rebuild_geography_index()
	reindex()
	_reset_npc_runtime()


func begin(hybrid := true, radii := RADII) -> void:
	reindex()
	_reset_npc_runtime()
	if hybrid: configure_simulation_levels(SimulationLevels.Mode.HYBRID, radii)
