extends SceneTree
## Isolated models only. OS CPU measurements need run.ps1.
const Config = preload("res://scripts/pds/config.gd")
const Metrics = preload("res://scripts/pds/metrics.gd")
const Contract = preload("res://tests/pds/contract_test.gd")
const Sim = preload("res://scripts/simulation.gd")

var output: String
var failures: Array = []
var checks := 0
var summary := {}
var first_difference := {}


func _initialize() -> void:
	var config := Config.parse(OS.get_cmdline_user_args())
	if config.is_empty():
		printerr("PDS_INVALID_ARGUMENTS")
		quit(2)
		return
	var root := OS.get_environment("PDS_RUN_ROOT")
	var folder := "res://reports/pds/" + Config.PROTOCOL + "/"
	if root.is_empty():
		root = folder + "direct/%d-%d" % [int(Time.get_unix_time_from_system()), OS.get_process_id()]
	if not root.begins_with(folder) or root.simplify_path() != root or root.contains("\\") \
			or not DisplayServer.get_name() == "headless":
		printerr("PDS_INVALID_OUTPUT_OR_DISPLAY")
		quit(2)
		return
	output = root.path_join(config.case)
	if DirAccess.make_dir_recursive_absolute(root) != OK or DirAccess.make_dir_absolute(output) != OK:
		printerr("PDS_OUTPUT_EXISTS_OR_UNAVAILABLE")
		quit(2)
		return
	summary = {"config": config, "version": Engine.get_version_info().string, "debug": OS.is_debug_build(),
		"renderer": DisplayServer.get_name(), "logical_processors": OS.get_processor_count(),
		"pid": OS.get_process_id(), "arguments": Array(OS.get_cmdline_user_args())}
	call_deferred("_run", config.case)


func _run(profile: String) -> void:
	if profile in ["contract", "model"]: _contract()
	if profile == "probe": _probe()
	if profile in ["ledger", "model"]:
		var trial = load("res://tests/pds/ledger_test.gd").new()
		trial.run(output)
		checks += trial.checks
		failures.append_array(trial.failures)
		summary.ledger = trial.results
		_store("ledger-checkpoints.json", trial.checkpoints)
		if not trial.failures.is_empty(): _store("first-ledger-failure.json", trial.failures[0])
		if not trial.results.get("complete", false): failures.append("incomplete ledger checks")
	if checks <= 0: failures.append("no checks")
	summary.checks = checks
	summary.failures = failures
	summary.passed = failures.is_empty()
	_store("checks.json", summary)
	print("PDS_RESULT ", profile, " checks=", checks, " failures=", failures.size(), " ", output)
	for failure in failures.slice(0, 10): printerr(failure)
	quit(0 if failures.is_empty() else 1)


func _store(file: String, value: Variant) -> void:
	var stream := FileAccess.open(output.path_join(file), FileAccess.WRITE)
	if stream == null:
		failures.append("Cannot write " + file)
		return
	stream.store_string(JSON.stringify(value, "", true, true) + "\n")
	stream.flush()
	if stream.get_error() != OK: failures.append("Write failed " + file)


func _compare(reference: Contract, trial: Contract, name: String) -> void:
	checks += 1
	if trial.checkpoints == reference.checkpoints and trial.traces == reference.traces \
			and trial.census == reference.census and trial.matrix == reference.matrix: return
	failures.append(name + " replay divergence")
	if not first_difference.is_empty(): return
	first_difference = {"pass": name}
	for label in reference.traces:
		if trial.traces.get(label) == reference.traces[label] \
				and trial.checkpoints.get(label) == reference.checkpoints[label]: continue
		first_difference.fixture = label
		first_difference.expected = reference.checkpoints[label]
		first_difference.observed = trial.checkpoints.get(label)
		for key in ["events", "draws"]:
			var a: Array = reference.traces[label][key]
			var b: Array = trial.traces.get(label, {}).get(key, [])
			for i in maxi(a.size(), b.size()):
				if i < a.size() and i < b.size() and a[i] == b[i]: continue
				first_difference[key] = [i, a.slice(i, i + 1), b.slice(i, i + 1)]
				break
		break
	_store("first-divergence.json", first_difference)


func _contract() -> void:
	var reference: Contract
	summary.passes = {}
	for name in ["off1", "on1", "off2", "on2"]:
		if DirAccess.make_dir_absolute(output.path_join(name)) != OK:
			failures.append("Cannot reserve " + name)
			return
		var trial := Contract.new()
		trial.run(name.begins_with("on"), output.path_join(name))
		checks += trial.checks.size()
		if trial.checks.is_empty() or not trial.checkpoints.has("worker"): failures.append("incomplete pass " + name)
		for error in trial.failures: failures.append([name, error])
		_store(name + "/assertions.json", trial.checks)
		_store(name + "/metrics.json", trial.totals.report())
		_store(name + "/checkpoints.json", trial.checkpoints)
		_store(name + "/trace.json", trial.traces)
		summary.passes[name] = {"checks": trial.checks.size(), "fixtures": trial.checkpoints.size(),
			"alternate_dispatches": trial.alternate_dispatches,
			"state_sha256": FileAccess.get_sha256(output.path_join(name + "/checkpoints.json")),
			"trace_sha256": FileAccess.get_sha256(output.path_join(name + "/trace.json"))}
		if reference == null:
			reference = trial
			_store("census.json", trial.census)
			_store("matrix.json", trial.matrix)
		else:
			_compare(reference, trial, name)


func _sample(s: Sim, mode: String, n: int) -> Dictionary:
	var collector := Metrics.new(mode != "disabled")
	var observed := mode != "plain"
	var trace := mode == "trace"
	var rows := []
	var total := 0
	var actor := s.player()
	var started := Time.get_ticks_usec()
	for i in n:
		if observed: collector.begin_scope("query", s.clock_step, "player", "H")
		var price := s.cost(actor, "move")
		total += price
		if observed:
			collector.count("cost", 1, s.clock_step, "player", "H")
			collector.end_scope("query")
			if trace: rows.append([s.clock_step, "cost", "player", "H", 0, ["move", -1, price], str(s.rng.state)])
	var elapsed := Time.get_ticks_usec() - started
	return {"mode": mode, "n": n, "total": total, "rng": str(s.rng.state), "rows": rows.size(),
		"usec": elapsed, "counters": collector.counts, "complete": collector.complete()}


func _probe() -> void:
	if OS.get_environment("PDS_CPU_HANDSHAKE") != "1":
		failures.append("run the probe via tools/pds/run.ps1")
		return
	# A read-only rule query needs no world clock or scheduled turns.
	var s := Sim.new()
	s.behaviour_policy = Sim.BehaviourPolicy.ORIGINAL
	s._simulation_mode = Sim.SimulationLevels.Mode.LEGACY
	s.managed_queries.enabled = false
	s.planning_batch.thread_limit = 0
	if not s.start(Config.SEED, "Volunteer", Contract.ROOM).is_empty():
		failures.append("probe generation")
		return
	var initial := str(s.rng.state)
	var state := JSON.stringify([s.actors, s.blocks, initial], "", true, true).sha256_text()
	for mode in Config.MODES: _sample(s, mode, 1000)
	summary.samples = []
	for rep in Config.REPETITIONS:
		for k in Config.MODES.size():
			var mode: String = Config.MODES[(rep + k) % Config.MODES.size()]
			var key := "%02d" % summary.samples.size()
			_store(key + ".ready", mode)
			var deadline := Time.get_ticks_msec() + 15000
			while not FileAccess.file_exists(output.path_join(key + ".go")):
				if Time.get_ticks_msec() > deadline:
					failures.append("CPU sampler missing")
					return
				OS.delay_msec(1)
			var data := _sample(s, mode, Config.PROBE_ITERATIONS)
			_store(key + ".done", data)
			while not FileAccess.file_exists(output.path_join(key + ".ack")):
				if Time.get_ticks_msec() > deadline:
					failures.append("CPU acknowledgement missing")
					return
				OS.delay_msec(1)
			data.state_sha256 = JSON.stringify([s.actors, s.blocks, str(s.rng.state)], "", true, true).sha256_text()
			summary.samples.append(data)
			checks += 1
			var expected: int = data.n if mode in ["counts", "trace"] else 0
			if data.total != data.n or data.rng != initial or data.state_sha256 != state or not data.complete \
					or data.counters.get("cost/player/H/4800/main", 0) != expected \
					or data.rows != (data.n if mode == "trace" else 0):
				failures.append("probe mismatch " + key)
