extends SceneTree
## Daily audits on an uninterrupted owner. No overrides of planning or rules.
const Cohort = preload("res://tests/balance_cohort_runs.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Suburbs = preload("res://scripts/suburb_index.gd")
const Counters = preload("res://scripts/performance_counters.gd")
const Registry = preload("res://scripts/population_registry.gd")
const World = preload("res://scripts/world_builder.gd")
const TOTALS := ["buildings", "ruins", "ransacked", "resources", "labs", "functional_resources",
	"functional_hospitals", "functional_labs", "powered_resources", "held_safehouses",
	"accessible_safehouses", "connected_refuges", "vsb_entries", "equipped_constructors",
	"running_constructors", "constructors", "technicians", "revival_capacity", "ransackers", "seeking", "total"] + Registry.COUNT_KEYS


class City extends Cohort.Trial:
	var regions := Suburbs.new()
	var crossings := 0
	var human_losses := 0
	var returns := 0
	var identities := []
	var bands := []
	var collapses := 0
	var recoveries := 0
	var lost := {}

	func _relocate(a: Dictionary, from: int, to: int) -> void:
		super._relocate(a, from, to)
		if a.id and a.last_action == "move" and not a.down and regions.by_site[from] != regions.by_site[to]:
			crossings += 1

	func die(a: Dictionary, penalty: int = 0) -> void:
		if a.id == 0: records[0].deaths += 1
		elif a.human: human_losses += 1
		super.die(a, penalty)

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		if a.id and command == "stand" and a.human and a.down: returns += 1
		super.execute(a, command, target_id, data)

	func identity(a: Dictionary) -> Array:
		return [a.id, a.first, a.last, a.adjective, a.sex, a.job, a.original_human, a.prefers_undead]

	func prepare() -> void:
		start_tracking()
		regions.rebuild(self)
		for a in actors: identities.append(identity(a))
		performance_counters = Counters.new()

	func verify(city: Cohort.Sim) -> String:
		var errors := city.population_errors()
		if not errors.is_empty(): return str(errors)
		if identities.size() != city.actors.size(): return "Roster size changed"
		var items := {}
		for a: Dictionary in city.actors:
			if identity(a) != identities[a.id]: return "Identity changed at %d" % a.id
			for item in a.inventory:
				if items.has(item.uid): return "Duplicate item %d" % item.uid
				items[item.uid] = true
			for key in ["grasped_by", "grasp_target", "trail_from"]:
				if a[key] < -1 or a[key] >= identities.size(): return "Invalid %s at %d" % [key, a.id]
			for key in ["memory", "home", "supply_goal", "route_goal", "heard_call_site", "scout_site"]:
				if a[key] < -1 or a[key] >= blocks.size(): return "Invalid %s at %d" % [key, a.id]
			for site in a.route:
				if site < 0 or site >= blocks.size(): return "Invalid route"
			for skills in [a.human_skills, a.zombie_skills]:
				for skill in skills:
					if skills.count(skill) != 1: return "Duplicate skill at %d" % a.id
		return ""

	func sample() -> Dictionary:
		var error := verify(self)
		if not error.is_empty(): return {"error":error}
		var errors := audit()
		if not errors.is_empty(): return {"error":str(errors)}
		var row := {"rng":str(rng.state), "actions":metrics.npc_actions, "deaths":metrics.deaths,
			"player_deaths":records[0].deaths, "human_losses":human_losses, "injections":metrics.revivals,
			"returns":returns, "crossings":crossings, "classes":{}, "skills":learned_skills,
			"human_skills":0, "zombie_skills":0, "xp_earned":0, "barricades":[0,0,0,0,0,0,0,0],
			"planner_calls":performance_counters.decisions, "routes":performance_counters.path_queries,
			"events":world_events.started, "finished":world_events.finished}
		for r in records:
			row.xp_earned += r.earned_xp
			row.human_skills += r.human_skill_purchases
			row.zombie_skills += r.zombie_skill_purchases
		for b in blocks:
			if is_building(b): row.barricades[b.barricade] += 1
		for key in TOTALS: row[key] = 0
		regions.reindex(spatial)
		for id in regions.regions.size():
			var r := regions.statistics(self, id)
			for key in TOTALS: row[key] += r[key]
			var band: String = r.classification
			row.classes[band] = row.classes.get(band, 0) + 1
			# Follow each suburb. Require an observed loss before counting a return.
			if id == bands.size(): bands.append(band)
			if band in ["RED", "GREY"] and bands[id] not in ["RED", "GREY"]:
				collapses += 1
				lost[id] = true
			elif band in ["YELLOW", "GREEN"] and lost.erase(id):
				recoveries += 1
			bands[id] = band
		row.collapses = collapses
		row.recoveries = recoveries
		row.ruin_pct = 100.0 * row.ruins / maxi(1, row.buildings)
		row.humans = row.survivors_inside + row.survivors_outside
		row.zombies = row.zombies_inside + row.zombies_outside
		var counts := population_registry.counts()
		for key in counts:
			if counts[key] != row[key]: return {"error":"Suburb mismatch " + key}
		if simulation_levels != null:
			var arrivals := 0
			var departures := 0
			for r in strategic.index.regions:
				arrivals += r.arrivals
				departures += r.departures
			if crossings != arrivals or crossings != departures: return {"error":"Movement mismatch"}
		return row


func create_city() -> City:
	return City.new()


func create_reload_city() -> Cohort.Sim:
	return Cohort.Sim.new()


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [6, 7] or args[0] not in ["LEGACY", "HYBRID"] or not args[1].is_valid_int() \
			or args[2] not in ["malton", "random"] or args[3] not in ["easy", "medium", "hard", "4000"] \
			or int(args[4]) < 1 or not args[5].is_valid_identifier():
		return _fail("Expected MODE SEED MAP PRESET DAYS RUN_ID [POLICY]")
	var config := {"mode":args[2], "difficulty":args[3]}
	if args[2] == "random":
		config.merge({"width":30, "height":20, "malls":1, "forts":0, "zoos":0})
	if args[3] == "4000": config.merge({"survivors":2000, "zombies":2000})
	var city := create_city()
	if OS.get_environment("NPC_DISABLE_WHACK") == "1": city.whack_n_fak = false
	if args.size() == 7:
		if not Cohort.Sim.BehaviourPolicy.has(args[6]): return _fail("Invalid behaviour policy")
		city.behaviour_policy = Cohort.Sim.BehaviourPolicy[args[6]]
	var mode := Levels.Mode.HYBRID if args[0] == "HYBRID" else Levels.Mode.LEGACY
	city.configure_simulation_levels(mode)
	var error := city.start(int(args[1]), "Private", config)
	if not error.is_empty(): return _fail(error)
	var expected := World.population_defaults(city.width, city.height, args[3])
	if args[3] == "4000": expected = Vector2i(2000, 2000)
	city.prepare()
	var output := FileAccess.open("res://.runtime/" + args[5] + "/daily.jsonl", FileAccess.WRITE)
	if output == null: return _fail("Cannot open daily output")
	var first := city.clock_step
	for day in range(int(args[4]) + 1):
		var started := Time.get_ticks_usec()
		if day: city.advance_steps(city.DAY_STEPS)
		var elapsed := Time.get_ticks_usec() - started
		var row := city.sample()
		if row.has("error"): return _fail("Day %d " % day + row.error)
		if row.total != expected.x + expected.y or row.humans != expected.x - city.human_losses + city.returns \
				or city.clock_step != first + day * city.DAY_STEPS:
			return _fail("Population or clock mismatch " + str(row))
		row.merge({"day":day, "mode":args[0], "seed":int(args[1]), "map":args[2], "preset":args[3],
			"whack_n_fak":city.whack_n_fak,
			"policy":Cohort.Sim.BehaviourPolicy.find_key(city.behaviour_policy),
			"advance_us":elapsed if day else 0, "static_bytes":OS.get_static_memory_usage()})
		if day == int(args[4]) or row.get("collapsed", false):
			var path := "user://campaign.json"
			if city.save_to(path) != OK: return _fail("Save failed")
			row.save_bytes = FileAccess.open(path, FileAccess.READ).get_length()
			row.save_sha256 = FileAccess.get_sha256(path)
			var loaded := create_reload_city()
			loaded.whack_n_fak = city.whack_n_fak
			loaded.behaviour_policy = city.behaviour_policy
			loaded.configure_simulation_levels(mode)
			started = Time.get_ticks_usec()
			error = loaded.load_from(path)
			row.load_us = Time.get_ticks_usec() - started
			if not error.is_empty(): return _fail(error)
			error = city.verify(loaded)
			if not error.is_empty() or city.population_registry.counts() != loaded.population_registry.counts() \
					or city.world_events.data() != loaded.world_events.data() or city.rng.state != loaded.rng.state \
					or city.clock_step != loaded.clock_step or city.metrics != loaded.metrics:
				return _fail("Round trip failed " + error)
		output.store_line(JSON.stringify(row))
		output.flush()
		if row.get("collapsed", false): break
	output.close()
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
