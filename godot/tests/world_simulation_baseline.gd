extends SceneTree
## Original Malton benchmark. Run via tools/world_simulation_baseline.ps1.
const Sim = preload("res://scripts/simulation.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const C = preload("res://scripts/catalog.gd")
const Counters = preload("res://scripts/performance_counters.gd")
const Game = preload("res://scripts/interface.gd")
const Scene = preload("res://main.tscn")
const REST_AP := 10
const PLAY_MINUTES := 12
const SAVE := "user://baseline.json"

var sim: Sim
var counters := Counters.new()
var game: Game
var report := {}
var folder: String
var mode: String
var npcs: int
var frames := PackedInt64Array()


func _initialize() -> void:
	sim = create_simulation()
	_run.call_deferred()


func create_simulation() -> Sim:
	return Sim.new()


func diagnostics() -> Dictionary:
	return {}


func begin_diagnostics() -> void:
	pass


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if OS.get_environment("NPC_DISABLE_WHACK") == "1": sim.whack_n_fak = false
	if args.size() < 4 or args.size() > 9 or not args[0].is_valid_identifier():
		return _fail("Expected run ID, case, population, seed, optional simulation, clock, sleep and behaviour modes.")
	folder = "res://.runtime/" + args[0] + "/"
	mode = args[1]
	if (mode == "late") != (args.size() == 9): return _fail("Only late runs require a comparison batch.")
	npcs = int(args[2])
	var world_seed := int(args[3])
	var simulation_mode := args[4] if args.size() >= 5 else "LEGACY"
	if simulation_mode not in ["LEGACY", "HYBRID"]: return _fail("Invalid simulation mode.")
	var clock_mode := args[5] if args.size() >= 6 else "PROJECT"
	if clock_mode not in ["PROJECT", "FIXED", "DEADLINE"]: return _fail("Invalid clock mode.")
	if clock_mode != "PROJECT": sim.deadline_aware = clock_mode == "DEADLINE"
	if args.size() >= 7:
		if args[6] not in ["PROJECT", "STANDARD", "ACCELERATED"]: return _fail("Invalid sleep mode.")
		if args[6] != "PROJECT": sim.accelerated_sleep = args[6] == "ACCELERATED"
	var level_mode := Levels.Mode.HYBRID if simulation_mode == "HYBRID" else Levels.Mode.LEGACY
	sim.configure_simulation_levels(level_mode)
	if args.size() >= 8:
		if not Sim.BehaviourPolicy.has(args[7]): return _fail("Invalid behaviour policy.")
		sim.behaviour_policy = Sim.BehaviourPolicy[args[7]]
	var rendered := DisplayServer.get_name() != "headless"
	if mode not in ["day", "sleep", "rest", "play", "late"] or (rendered and mode in ["day", "late"]):
		return _fail("Invalid mode.")
	var humans := npcs >> 1
	var error := ""
	var source_hash := ""
	if mode == "late":
		if not args[8].is_valid_identifier(): return _fail("Invalid comparison batch.")
		var source := "res://.runtime/%s_%s_%s_malton_4000_%d_stationary_survivor_30/Malton Reborn/campaign.json" % [
			args[8], simulation_mode, args[7], world_seed]
		source_hash = FileAccess.get_sha256(source)
		error = sim.load_from(source)
		if sim.world_seed != world_seed or sim.clock_step != 4800 + 30 * sim.DAY_STEPS:
			return _fail("Expected a matched B11 day-30 save. " + error)
	else:
		error = sim.start(world_seed, "Private", {"mode":"malton", "survivors":humans, "zombies":npcs - humans})
	if not error.is_empty() or sim.world_mode != "malton" or sim.blocks.size() != 10000 or sim.actors.size() != npcs + 1:
		return _fail("Unexpected city or population. " + error)
	var minutes: int = {"day":1440, "late":120, "sleep":C.AP_CAP * C.RECOVERY_MINUTES,
		"rest":REST_AP * C.RECOVERY_MINUTES, "play":PLAY_MINUTES}[mode]
	if mode in ["rest", "sleep"]:
		sim.player().ap = 0 if mode == "sleep" else C.AP_CAP - REST_AP
	var steps := minutes * C.CLOCK_STEPS_PER_MINUTE
	var first := sim.clock_step
	var opening_actions: int = sim.metrics.npc_actions
	var audit := OS.get_environment("NPC_S0_AUDIT") == "1"
	report = {"mode":mode, "simulation_mode":simulation_mode, "npcs":npcs, "seed":world_seed, "rendered":rendered,
		"whack_n_fak":sim.whack_n_fak,
		"policy":Sim.BehaviourPolicy.find_key(sim.behaviour_policy),
		"clock_mode":"DEADLINE" if sim.deadline_aware else "FIXED",
		"engine":Engine.get_version_info().string, "cpu":OS.get_processor_name(),
		"threads":OS.get_processor_count(), "site":sim.current_block(sim.player()).id,
		"initial":_snapshot(sim), "player_start_ap":sim.player().ap}
	if mode == "late": report.source_sha256 = source_hash
	if audit: report.initial_integrity = integrity(sim)
	if sim.simulation_levels != null: report.levels_initial = sim.simulation_levels.diagnostics()
	if rendered:
		game = Scene.instantiate() as Game
		game.sim = sim
		root.add_child(game)
		game.set_process(false)
		for i in 30: await process_frame
		report.gpu = RenderingServer.get_video_adapter_name()
		report.viewport = str(root.size)
		report.classic = game._uses_classic_interface()
	sim.performance_counters = counters
	begin_diagnostics()
	# Exclude setup, censuses and serialization from the process CPU interval.
	_write("ready", str(OS.get_process_id()))
	var deadline := Time.get_ticks_msec() + 30000
	while not FileAccess.file_exists(folder + "go"):
		if Time.get_ticks_msec() > deadline: return _fail("Sampler timeout.")
		await process_frame
	var started := Time.get_ticks_usec()
	if mode in ["rest", "sleep"]:
		if rendered:
			if mode == "rest": game.begin_rest(REST_AP)
			else: game.begin_sleep()
		else:
			error = sim.begin_rest(REST_AP) if mode == "rest" else sim.begin_sleep()
		if not sim.resting: return _fail("Recovery rejected. " + error)
		report.target_speed = sim.time_speed()
	if rendered:
		await _rendered(first, steps, started)
	elif mode == "play":
		for i in range(0, PLAY_MINUTES, 2):
			if not sim.act("search").ok: return _fail("Search rejected.")
			sim.advance(2)
	else:
		sim.advance_steps(steps)
	report.wall_us = Time.get_ticks_usec() - started
	_write("done", "")
	report.merge(diagnostics())
	if audit: report.final_integrity = integrity(sim)
	if sim.simulation_levels != null:
		report.levels_final = sim.simulation_levels.diagnostics()
		report.neighbourhood_interval_minutes = sim.neighbourhood.interval_minutes
		report.neighbourhood_rounds = sim.neighbourhood.rounds
		report.neighbourhood_actions = sim.neighbourhood.actions
		report.strategic_interval_minutes = sim.strategic.interval_minutes
		report.strategic_assessments = sim.strategic.assessments
		report.strategic_rounds = sim.strategic.rounds
		report.strategic_actions = sim.strategic.actions
		report.strategic_migrations = sim.strategic.migrations
		report.events_started = sim.world_events.started
		report.events_finished = sim.world_events.finished
		report.events_live = sim.world_events.events.size()
	report.static_bytes = OS.get_static_memory_usage()
	report.steps = sim.clock_step - first
	report.skipped_steps = counters.skipped_steps
	report.session_plans = sim.sessions.plans
	report.session_estimates = sim.sessions.estimates
	report.session_requests = sim.sessions.requests
	report.session_rounds = sim.sessions.dispatches
	report.session_workers = sim.sessions.workers
	report.session_actions = sim.sessions.actions
	report.ap_grants = counters.ap_grants
	report.achieved_speed = minutes * 1000000.0 / report.wall_us
	report.player_end_ap = sim.player().ap
	if counters.skipped_steps < 0 or counters.skipped_steps > steps or (not sim.deadline_aware and counters.skipped_steps):
		return _fail("Invalid skip count.")
	if report.steps != steps or counters.clock_steps != steps or counters.path_queries != sim.route_cache.requests:
		return _fail("Step or route totals disagree. " + str(report))
	if mode in ["rest", "sleep"] and (sim.resting or sim.player().ap != C.AP_CAP):
		return _fail("Incomplete recovery. " + sim.last_rest_notice)
	if mode == "play" and sim.player().ap != C.AP_CAP - 6:
		return _fail("Expected six searches.")
	if rendered:
		if report.drawn < 1 or frames.is_empty(): return _fail("No rendered frames.")
		_write("frames.csv", "wall_us\n" + "\n".join(Array(frames).map(func(t): return str(t))))
		frames.sort()
		report.frames = frames.size()
		report.worst_us = frames[-1]
		for p in [50, 95, 99]:
			report["p%d_us" % p] = frames[ceili(frames.size() * p / 100.0) - 1]
		game.queue_free()
	report.merge({"simulation_us":counters.simulation_usec, "planner_calls":counters.decisions,
		"decision_us":counters.decision_usec, "ap_us":counters.ap_usec, "ap_updates":counters.ap_updates,
		"actions":sim.metrics.npc_actions - opening_actions, "routes":counters.path_queries, "astar":sim.route_cache.searches,
		"managed_ready":sim.managed_queries.is_ready(), "rng":str(sim.rng.state), "final":_snapshot(sim)})
	if report.final.npcs != npcs or not report.final.index_ok or not report.initial.index_ok:
		return _fail("Population or index invariant failed.")
	if mode in ["day", "sleep", "rest"] or (mode == "late" and audit):
		if sim.save_to(SAVE) != OK: return _fail("Save failed.")
		report.save_bytes = FileAccess.open(SAVE, FileAccess.READ).get_length()
		report.save_sha256 = FileAccess.get_sha256(SAVE)
	if mode == "day":
		var loaded := Sim.new()
		loaded.behaviour_policy = sim.behaviour_policy
		loaded.whack_n_fak = sim.whack_n_fak
		loaded.configure_simulation_levels(level_mode)
		var load_start := Time.get_ticks_usec()
		error = loaded.load_from(SAVE)
		report.load_us = Time.get_ticks_usec() - load_start
		if not error.is_empty() or loaded.clock_step != sim.clock_step or loaded.rng.state != sim.rng.state or _snapshot(loaded) != report.final:
			return _fail("Round trip failed. " + error)
		if loaded.world_events.data() != sim.world_events.data():
			return _fail("World events changed during reload.")
	_write("result.json", JSON.stringify(report, "\t"))
	quit()


func integrity(city: Sim) -> Dictionary:
	var ownership := []
	var routes := []
	for id in range(1, city.actors.size()):
		var a: Dictionary = city.actors[id]
		var member := city.population_registry.membership(id)
		ownership.append([member, city.npc_schedule.due_step(id), city.sessions.arrivals.due_step(id)])
		routes.append([a.route_goal, Array(a.route)])
	return {
		"ownership":JSON.stringify([ownership, city.neighbourhood.save_work(),
			city.strategic.save_work(), city.world_events.data()]).sha256_text(),
		"routes":JSON.stringify(routes).sha256_text(),
	}


func _rendered(first: int, steps: int, started: int) -> void:
	var drawn := Engine.get_frames_drawn()
	var previous := started
	var next_search := first
	game.set_process(true)
	while true:
		if mode == "play" and sim.clock_step >= next_search:
			game.dispatch("search")
			next_search += 2 * C.CLOCK_STEPS_PER_MINUTE
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append(now - previous)
		previous = now
		# Never inspect the worker's mutable simulation while it owns recovery.
		if mode == "play":
			if sim.clock_step >= first + steps: break
		elif not game.resting:
			break
		if now - started > 300000000:
			game._join_sleep_thread()
			break
	game.set_process(false)
	report.drawn = Engine.get_frames_drawn() - drawn
	report.thread_enabled = game.threaded_sleep_enabled if mode == "sleep" else game.threaded_rest_enabled


func _snapshot(s: Sim) -> Dictionary:
	var errors := s.population_errors()
	if not errors.is_empty(): push_error(errors[0])
	var counts := {"npcs":s.actors.size()-1, "humans":0, "zombies":0, "dormant":0,
		"down_undead":0, "revivifying":0, "seeking":0, "deaths":s.metrics.deaths,
		"revivals":s.metrics.revivals, "buildings":0, "ransacked":0, "ruined":0,
		"barricaded":0, "closed":0, "generators":0, "powered":0, "scheduled":0, "index_ok":errors.is_empty()}
	var seen := {}
	for site in s.spatial:
		for id in s.spatial[site]:
			if seen.has(id) or s.current_block(s.actors[id]).id != site: counts.index_ok = false
			seen[id] = true
	for id in s.actors.size():
		var a: Dictionary = s.actors[id]
		if id != a.id or not seen.has(id): counts.index_ok = false
		if id == 0: continue
		var ticket: int = s.npc_schedule.due_step(id)
		if not a.dormant and s.npc_in_detail(a):
			if ticket != s._npc_due(a) or ticket <= s.clock_step: counts.index_ok = false
			counts.scheduled += 1
		elif ticket != -1: counts.index_ok = false
		if a.dormant: counts.dormant += 1
		elif a.down and a.human: counts.revivifying += 1
		elif a.down: counts.down_undead += 1
		elif a.human: counts.humans += 1
		else:
			counts.zombies += 1
			if a.wants_revive: counts.seeking += 1
	for b: Dictionary in s.blocks:
		if not s.is_building(b): continue
		counts.buildings += 1
		if b.ruin >= 3: counts.ruined += 1
		elif b.ransack_hits > 0: counts.ransacked += 1
		if s.barricade_strength(b) > 0: counts.barricaded += 1
		if s.doors_closed(b): counts.closed += 1
		if b.generator: counts.generators += 1
		if s.powered(b): counts.powered += 1
	return counts


func _write(name: String, value: String) -> void:
	var file := FileAccess.open(folder + name, FileAccess.WRITE)
	file.store_string(value)
	file.close()


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
