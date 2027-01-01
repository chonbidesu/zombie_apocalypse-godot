extends "res://scripts/simulation.gd"
## Recording owner for isolated rule audits only. No remote simulation.
const Metrics = preload("res://scripts/pds/metrics.gd")
const Config = preload("res://scripts/pds/config.gd")

# Forward every draw to Godot. String states avoid JSON rounding of 64-bit values.
class RecordedStream extends RefCounted:
	var native := RandomNumberGenerator.new()
	var draws: Array = []
	var seed: int:
		get: return native.seed
		set(value): native.seed = value
	var state: int:
		get: return native.state
		set(value): native.state = value

	func randf() -> float:
		var value := native.randf()
		draws.append(["randf", value, str(state)])
		return value

	func randf_range(low: float, high: float) -> float:
		var value := native.randf_range(low, high)
		draws.append(["randf_range", low, high, value, str(state)])
		return value

	func randi_range(low: int, high: int) -> int:
		var value := native.randi_range(low, high)
		draws.append(["randi_range", low, high, value, str(state)])
		return value


class RecordingPlanner extends NpcPlanner:
	func prepare(s, a: Dictionary) -> Dictionary:
		if s.guard("prepare", a.id): s.violations.append("speculative planning")
		return {}

	func turn(s, a: Dictionary) -> int:
		if not s.guard("planner", a.id): return 0
		s.record("planner", a.id)
		return super.turn(s, a)

	func _offer(s, a: Dictionary, value: float, command: String, target: int = -1, data: Dictionary = {}) -> void:
		if not s.guard("offer", a.id): return
		s.record("offer", a.id, [command, target, value])
		super._offer(s, a, value, command, target, data)


var observer: Metrics
var events: Array = []
var touched := {}
var scans := {}
var violations: Array[String] = []
var remote := {}
var route_actor := -1
var audit := false
var alternate_dispatches := 0
var inventory_changes := 0


func _init(enabled: bool = true) -> void:
	observer = Metrics.new(enabled)
	rng = RecordedStream.new()
	npc_planner = RecordingPlanner.new()
	_simulation_mode = SimulationLevels.Mode.LEGACY
	behaviour_policy = BehaviourPolicy.ORIGINAL
	npc_plan_on_turn = true
	npc_local_awareness = true
	planning_batch.thread_limit = 0
	managed_queries.enabled = false
	managed_queries.planner_enabled = false


func isolated() -> bool:
	return simulation_levels == null and _simulation_mode == SimulationLevels.Mode.LEGACY \
		and behaviour_policy == BehaviourPolicy.ORIGINAL and npc_plan_on_turn and npc_local_awareness \
		and not managed_queries.enabled and not managed_queries.is_ready() \
		and planning_batch.thread_limit == 0 and planning_batch.batches == 0


func guard(cause: String, id: int) -> bool:
	if not isolated():
		violations.append("conflicting configuration")
		return false
	if remote.has(id):
		violations.append("remote %s %d" % [cause, id])
		return false
	return true


func _collective_work() -> void:
	alternate_dispatches += 1
	violations.append("alternate dispatch")


func _owner(id: int) -> String:
	if id < 0: return "world"
	if id == 0: return "player"
	return "remote" if remote.has(id) else "local"


func _side(id: int) -> String:
	if id < 0 or id >= actors.size(): return "-"
	return "H" if actors[id].human else "Z"


func record(cause: String, id: int = -1, details: Variant = null) -> void:
	var owner := _owner(id)
	var faction := _side(id)
	if id >= 0: touched[id] = touched.get(id, 0) + 1
	observer.count(cause, 1, clock_step, owner, faction)
	events.append([clock_step, cause, owner, faction, id, details, str(rng.state)])


func scan(site: String, size: int) -> bool:
	if not audit:
		violations.append("full pass " + site)
		return false
	scans[site] = scans.get(site, 0) + 1
	record("pass." + site, -1, size)
	observer.count("visits." + site, size, clock_step)
	return true


func start(seed_value: int = Config.SEED, occupation: String = "Volunteer", config: Dictionary = {}) -> String:
	if not isolated(): return "Conflicting configuration"
	for key in config:
		if key not in ["mode", "width", "height", "counts", "survivors", "zombies", "difficulty",
				"malls", "forts", "zoos", "cathedrals", "mansions", "power_stations", "stadiums"]:
			return "Unsupported world option"
	if config.get("mode", "sandbox") not in ["sandbox", "random", "malton"]: return "Unsupported map"
	for key in ["survivors", "zombies"]:
		var n = config.get(key, 0)
		if not n is int or n < 0 or n > (2000 if key == "survivors" else 4000):
			return "Invalid population"
	var previous := audit
	audit = true
	observer.begin_scope("generation")
	var error := super.start(seed_value, occupation, config)
	observer.end_scope("generation")
	record("start", -1, [seed_value, occupation, config, error])
	audit = previous
	return error


func _reset_npc_runtime(saved_memory: Variant = [], from_hybrid: bool = false) -> void:
	if from_hybrid or not isolated():
		violations.append("alternate reset")
		return
	if scan("runtime.blocks", blocks.size()) and scan("runtime.tickets", actors.size()):
		super._reset_npc_runtime(saved_memory, false)


func _reconcile_npc_schedule() -> void:
	if scan("reconcile", actors.size() - 1): super._reconcile_npc_schedule()


func reindex() -> void:
	if scan("registry.rebuild", actors.size() - 1): super.reindex()


func reindex_spatial() -> void:
	if scan("spatial.rebuild", actors.size()): super.reindex_spatial()


func rebuild_geography_index() -> void:
	if scan("geography", blocks.size()): super.rebuild_geography_index()


func population() -> Dictionary:
	if not scan("population.blocks", blocks.size()): return {}
	scan("population.registry", population_registry._blocks.size())
	return super.population()


func _clock_step() -> void:
	# Flag an unlabelled refill, but never strand the base advance loop at this step.
	if (clock_step + 1) % Config.AP_STEPS == 0: scan("clock.ap", actors.size())
	observer.begin_scope("deadline", clock_step + 1)
	super._clock_step()
	observer.end_scope("deadline")
	record("clock")


func _ap_gain(a: Dictionary) -> int:
	record("ap_gain", a.id)
	return super._ap_gain(a)


func reanimate_bodies() -> void:
	if scan("midnight", actors.size()):
		observer.begin_scope("releases", clock_step)
		super.reanimate_bodies()
		observer.end_scope("releases")


func _daily_reset(a: Dictionary, step: int, deferred_site: int = -1) -> void:
	record("daily_reset", a.id)
	super._daily_reset(a, step, deferred_site)


func _schedule_npc(a: Dictionary, step: int) -> void:
	if not guard("schedule", a.id): return
	var old := npc_schedule.due_step(a.id)
	super._schedule_npc(a, step)
	record("schedule", a.id, [old, step, npc_schedule.due_step(a.id)])


func _npc_turn(a: Dictionary) -> int:
	if not guard("turn", a.id): return 0
	var previous := route_actor
	route_actor = a.id
	observer.begin_scope("planning", clock_step, _owner(a.id), _side(a.id))
	var result := super._npc_turn(a)
	observer.end_scope("planning")
	record("turn", a.id, result)
	route_actor = previous
	return result


func query_route(from_id: int, to_id: int) -> PackedInt64Array:
	if not guard("route", route_actor): return PackedInt64Array()
	var hits := route_cache.hits
	observer.begin_scope("path", clock_step, _owner(route_actor), _side(route_actor))
	var path := super.query_route(from_id, to_id)
	observer.end_scope("path")
	record("path_hit" if hits < route_cache.hits else "path_search", route_actor, [from_id, to_id, Array(path)])
	return path


func occupants(b: Dictionary, inside = null) -> Array:
	var found := super.occupants(b, inside)
	var ids: Array = spatial.get(b.id, [])
	for id in ids: touched[id] = touched.get(id, 0) + 1
	record("occupants", -1, [b.id, inside, ids.duplicate(), found.size()])
	return found


func cost(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> int:
	var price := super.cost(a, command, target_id, data)
	record("cost", a.id, [command, target_id, price])
	return price


func reason(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {},
		context_only: bool = false, known_cost: int = -1) -> String:
	var why := super.reason(a, command, target_id, data, context_only, known_cost)
	record("legal" if why.is_empty() else "rejected", a.id, [command, target_id, why])
	return why


func act(command: String, target_id: int = -1, data: Dictionary = {}) -> Dictionary:
	record("player_request", 0, [command, target_id, data.duplicate(true)])
	var result := super.act(command, target_id, data)
	if not result.ok: record("player_denied", 0, result.message)
	return result


func _try(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> bool:
	if not guard("try", a.id): return false
	record("npc_request", a.id, [command, target_id, data.duplicate(true)])
	var result := super._try(a, command, target_id, data)
	if not result: record("npc_denied", a.id, command)
	return result


func _snapshot(id: int) -> Array:
	if id < 0: return []
	var a: Dictionary = actors[id]
	return [a.human, a.down, a.hp, a.ap, a.xp, a.ready_at, a.busy_until, a.equipped, a.inventory.duplicate(true)]


func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
	if not guard("execute", a.id): return
	if command == "ruin" and not scan("ruin.scouts", actors.size()): return
	if command == "locate" and not scan("gps.blocks", blocks.size()): return
	if target_id >= 0 and not guard("target", target_id): return
	if target_id >= 0: touched[target_id] = touched.get(target_id, 0) + 1
	var before := [_snapshot(a.id), _snapshot(target_id)]
	record("execute", a.id, [command, target_id, data.duplicate(true), before])
	observer.begin_scope("resolution", clock_step, _owner(a.id), _side(a.id))
	super.execute(a, command, target_id, data)
	observer.end_scope("resolution")
	var after := [_snapshot(a.id), _snapshot(target_id)]
	record("effect", a.id, [command, target_id, after])
	for i in (2 if target_id >= 0 else 1):
		if before[i][8] != after[i][8]:
			inventory_changes += 1
			record("inventory", a.id if i == 0 else target_id, command)
	if a.id > 0 and a.ap < 0: violations.append("NPC debt")
	if not audit: return
	var errors := integrity()
	if not errors.is_empty(): violations.append("%s %s" % [command, errors])


func die(a: Dictionary, penalty: int = 0) -> void:
	record("die", a.id, [penalty, scent_trackers.size()])
	super.die(a, penalty)
	record("down", a.id, a.ready_at)


func _relocate(a: Dictionary, from: int, to: int) -> void:
	record("relocate", a.id, [from, to, scent_trackers.size()])
	super._relocate(a, from, to)


func learn(skill: String, actor_id: int = 0) -> String:
	if not guard("learn", actor_id): return "Forbidden purchase"
	var why := super.learn(skill, actor_id)
	record("learn", actor_id, [skill, why, actors[actor_id].xp])
	return why


func give_item(a: Dictionary, kind: String) -> void:
	super.give_item(a, kind)
	record("give_item", a.id, [kind, next_item_id - 1])


func consume(a: Dictionary, item: Dictionary) -> void:
	record("consume", a.id, [item.kind, item.uid])
	super.consume(a, item)


func roll_attack_hit(hit: float) -> bool:
	var result := super.roll_attack_hit(hit)
	record("hit" if result else "miss", -1, hit)
	return result


func integrity() -> PackedStringArray:
	if not scan("audit.integrity", actors.size()): return PackedStringArray(["audit disabled"])
	var errors := population_errors()
	var uids := {}
	for a in actors:
		if a.id > 0 and a.ap < 0 or a.xp < 0 or a.hp < 0 or a.down != (a.hp == 0):
			errors.append("invalid resources %d" % a.id)
		for item in a.inventory:
			if uids.has(item.uid) or item.uid < 1 or item.uid >= next_item_id or item.ammo < 0:
				errors.append("invalid item %s" % item.uid)
			uids[item.uid] = true
	return errors


func fingerprint() -> String:
	var state := [world_seed, world_config, blocks, actors, spatial, visited_neighbourhoods,
		minute, clock_step, clock_fraction, resting, sleeping, rest_target, rest_end_step,
		messages, event_sequence, scan_report, scan_minute, scan_cells, radio_defense,
		sense_report, scent_heatmap, scent_trackers, revive_sites, next_item_id, metrics,
		npc_planner.memory.save_records(), npc_cursor, npc_schedule._due, npc_schedule._steps, npc_schedule._buckets,
		next_dialogue, last_rest_notice, npc_landmark_version, _npc_landmark_views, npc_sex_counts,
		population_registry._blocks, _roster_size, str(rng.state)]
	return JSON.stringify(state, "", true, true).sha256_text()
