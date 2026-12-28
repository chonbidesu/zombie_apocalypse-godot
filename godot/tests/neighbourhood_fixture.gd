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
	record_action(self, a, command, target_id, data)
	super.execute(a, command, target_id, data)


static func record_action(city, a: Dictionary, command: String, target_id: int, data: Dictionary) -> void:
	var before: Dictionary = city.current_block(a)
	var price: int = city.cost(a, command, target_id, data)
	city.illegal = city.illegal or not city.reason(a, command, target_id, data).is_empty() or a.ap < price
	city.illegal = city.illegal or city.last_commit.get(a.id, -10) + 10 > city.clock_step
	city.last_commit[a.id] = city.clock_step
	city.trace.append([city.clock_step, a.id, command, target_id, before.id, a.inside,
		city.barricade_strength(before), city.doors_closed(before), price])
	city.spent += price
	city.commands[command] = city.commands.get(command, 0) + 1


func setup(seed_value: int, jobs: Array, zombies: int, kind: String) -> void:
	setup_city(self, seed_value, jobs, zombies, kind)


static func setup_city(city, seed_value: int, jobs: Array, zombies: int, kind: String) -> void:
	city.configure_simulation_levels(SimulationLevels.Mode.LEGACY)
	var error: String = city.start(seed_value, "Private", {"mode":"random", "width":16, "height":16,
		"counts":{}, "malls":0, "forts":0, "zoos":0, "survivors":jobs.size(), "zombies":zombies})
	assert(error.is_empty())
	var b: Dictionary = city.blocks[SITE]
	b.type = kind
	b.doors = city.has_doors(b)
	city.initialize_block(b)
	for a: Dictionary in city.actors:
		a.x = 0 if a.id == 0 else b.x
		a.y = 0 if a.id == 0 else b.y
		a.inside = a.id != 0 and a.human and city.is_building(b)
		if a.id == 0: continue
		a.home = SITE
		a.down = false
		a.dormant = false
		a.hp = 50
		a.inventory.clear()
		a.equipped = -1
		if a.human:
			a.job = jobs[a.id - 1]
			city._setup_player(a, a.job)
		else:
			a.next_think = city.now() + city.rng.randf_range(1.0, 8.0)
			a.zombie_skills = ["vigour_mortis", "memories", "ransack", "death_grip"]
	city.rebuild_geography_index()
	city.reindex()
	city._reset_npc_runtime()


func begin(hybrid := true, radii := RADII) -> void:
	begin_city(self, hybrid, radii)


static func begin_city(city, hybrid: bool, radii: Vector3i) -> void:
	city.reindex()
	city._reset_npc_runtime()
	if hybrid: city.configure_simulation_levels(SimulationLevels.Mode.HYBRID, radii)
