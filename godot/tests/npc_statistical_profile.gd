extends "res://tests/world_simulation_baseline.gd"
## Planning study. Time the existing HYBRID implementation without changing its decisions.
## Include AP session invitations, which re-enter resolve_block outside Strategic.tick.

class Distant extends "res://scripts/strategic.gd":
	var block_us := 0
	var invited_us := 0
	var calls := 0
	var queries := 0
	var sites := {}

	func resolve_block(s, site: int, invited: Dictionary = {}) -> int:
		var before: int = s.route_cache.requests
		var start := Time.get_ticks_usec()
		var delay := super.resolve_block(s, site, invited)
		var elapsed := Time.get_ticks_usec() - start
		block_us += elapsed
		if not invited.is_empty(): invited_us += elapsed
		calls += 1
		queries += s.route_cache.requests - before
		sites[Vector2i(site, s.period())] = true
		return delay


class Meter extends Sim:
	var first_step := 0
	var collective_us := 0
	var execute_us := 0
	var commands := {}
	var runs := {}
	var previous := {}
	var workers := {}

	func period() -> int:
		return (clock_step - first_step - 1) / (120 * C.CLOCK_STEPS_PER_MINUTE)

	func _collective_work() -> void:
		var start := Time.get_ticks_usec()
		super._collective_work()
		collective_us += Time.get_ticks_usec() - start

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		if not strategic.resolving:
			super.execute(a, command, target_id, data)
			return
		var worker := Vector2i(a.id, period())
		workers[worker] = true
		var key := ("human/" if a.human else "zombie/") + command
		commands[key] = commands.get(key, 0) + 1
		# Optimistic compression. Ignore changing preconditions, sites and intervening opponents.
		if previous.get(a.id) != key: runs[key] = runs.get(key, 0) + 1
		previous[a.id] = key
		var start := Time.get_ticks_usec()
		super.execute(a, command, target_id, data)
		execute_us += Time.get_ticks_usec() - start


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1 or (args.size() and not args[0].is_valid_identifier()):
		return _fail("Expected an optional B11 campaign batch for the late samples.")
	var sources := ["performance"]
	if args.size(): sources.append("late")
	for source in sources:
		var path := "res://reports/npc-behaviour-b11-%s.jsonl" % source
		for line in FileAccess.get_file_as_string(path).split("\n", false):
			var ref: Dictionary = JSON.parse_string(line)
			if ref.simulation_mode != "HYBRID" or ref.mode not in ["day", "late"]: continue
			if not _profile(ref, args): return _fail("Diverged from B11 " + str([ref.mode, ref.policy, ref.seed]))
	quit()


func _matches(city: Sim, reference: Dictionary) -> bool:
	# JSON reads integers as floats. Compare individual values using numeric equality.
	var current := _snapshot(city)
	for key in current:
		if current[key] != reference[key]:
			push_error("Mismatch " + str([key, current[key], reference[key]]))
			return false
	return current.size() == reference.size()


func _profile(ref: Dictionary, args: PackedStringArray) -> bool:
	var city := Meter.new()
	var far := Distant.new()
	city.strategic = far
	city.configure_simulation_levels(Levels.Mode.HYBRID)
	city.behaviour_policy = Sim.BehaviourPolicy[ref.policy]
	var error := ""
	if ref.mode == "day":
		error = city.start(int(ref.seed), "Private", {"mode":"malton", "survivors":2000, "zombies":2000})
	else:
		var path := "res://.runtime/%s_HYBRID_%s_malton_4000_%d_stationary_survivor_30/Malton Reborn/campaign.json" % [
			args[0], ref.policy, int(ref.seed)]
		if FileAccess.get_sha256(path) != ref.source_sha256: return false
		error = city.load_from(path)
	if not error.is_empty() or not _matches(city, ref.initial): return false
	city.performance_counters = Counters.new()
	city.first_step = city.clock_step
	var before: int = city.metrics.npc_actions
	var start := Time.get_ticks_usec()
	city.advance_steps(int(ref.steps))
	var elapsed := Time.get_ticks_usec() - start
	if not _matches(city, ref.final) or str(city.rng.state) != ref.rng or city.metrics.npc_actions - before != ref.actions:
		return false
	if city.performance_counters.decisions != ref.planner_calls or city.route_cache.requests != ref.routes:
		return false
	if far.rounds != ref.strategic_rounds or far.actions != ref.strategic_actions: return false
	print(JSON.stringify({"case":ref.mode, "seed":int(ref.seed), "policy":ref.policy, "elapsed_us":elapsed,
		"collective_us":city.collective_us, "resolve_us":far.block_us, "invited_us":far.invited_us,
		"execute_us":city.execute_us, "far_routes":far.queries, "routes":city.route_cache.requests,
		"calls":far.calls, "site_windows":far.sites.size(), "worker_windows":city.workers.size(),
		"far_actions":far.actions, "commands":city.commands, "runs":city.runs}))
	return true
