extends SceneTree

const Experiment = preload("res://tests/starting_xp_trial.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const ROUTES := {"Scout":100, "Medic":175, "Consumer":200, "Firefighter":200, "Doctor":250,
	"Private":325, "Police Officer":400, "NecroTech Lab Assistant":325}

var checks := 0
var failures := 0


func _initialize() -> void:
	var recipients := _opening(Levels.Mode.LEGACY, "random100")
	for mode in [Levels.Mode.HYBRID, Levels.Mode.LEGACY]:
		for policy in Experiment.POLICIES:
			var chosen := _opening(mode, policy)
			if policy.begins_with("random"):
				_check(chosen == recipients, "Grant selection is paired across modes and amounts")
		for grant in [false, true]:
			for syringe in [false, true]: _marker(mode, grant, syringe)
	print("Starting XP experiment %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _city(mode: Levels.Mode, humans: int, zombies: int) -> Experiment.Trial:
	var s := Experiment.Trial.new()
	s.configure_simulation_levels(mode)
	var error := s.start(41, "Private", {"mode":"random", "width":16, "height":16,
		"counts":{}, "malls":0, "forts":0, "zoos":0, "survivors":humans, "zombies":zombies})
	_check(error.is_empty(), "Generated trial world")
	return s


func _opening(mode: Levels.Mode, policy: String) -> Array:
	var s := _city(mode, 80, 12)
	var initial := s.actors.duplicate(true)
	var stream: int = s.rng.state
	s.prepare(policy)
	var chosen := []
	var jobs := {}
	var valid := true
	for a: Dictionary in s.actors:
		var expected: Dictionary = initial[a.id]
		if a.id != 0 and a.original_human:
			jobs[a.job] = true
			var price: int = 100 if policy == "priority" and not a.npc_necro_start else ROUTES[a.job]
			valid = valid and s.records[a.id].route_cost == price
			if policy.begins_with("specialists"):
				if a.job == "Scout": expected.xp = 100
				if a.npc_necro_start:
					expected.xp = 75
					if policy == "specialists_syringe":
						var item: Dictionary = s.item_kind(a, "syringe")
						valid = valid and not item.is_empty()
						expected.inventory.append(item)
			elif policy.begins_with("random") and a.xp > 0:
				expected.xp = 100 if policy == "random100" else 200
		if a.xp > 0: chosen.append(a.id)
		valid = valid and a == expected
	_check(valid and jobs.size() == ROUTES.size(), "Opening and occupation prices for " + policy)
	_check(s.rng.state == stream and s.grants == chosen.size(), "Selection leaves world RNG untouched")
	if policy.begins_with("random"): _check(s.grants == 20, "Quarter of survivors only")
	s.die(s.player())
	s.advance_steps(1200)
	_check(s.audit().is_empty() and s.population_errors().is_empty(), "Ledger includes stationary player deaths")
	return chosen


# Hold access constant. The same unsampled former human waits at a marker.
func _marker(mode: Levels.Mode, grant: bool, syringe: bool) -> void:
	var s := _city(mode, 1, 1)
	var site := s.block_at(8, 5)
	site.type = "cemetery"
	s.initialize_block(site)
	s.set_graffiti(site, "Revive point", true)
	s.player().x = 0
	s.player().y = 0
	for a: Dictionary in [s.actors[1], s.actors[2]]:
		a.x = site.x
		a.y = site.y
		a.home = site.id
		a.inside = false
		a.dormant = false
		a.down = false
		a.hp = 50
		a.ap = 50
		a.next_think = 481.0
	var worker: Dictionary = s.actors[1]
	worker.job = "NecroTech Lab Assistant"
	worker.equipped = -1
	worker.inventory.clear()
	s._setup_player(worker, worker.job)
	if syringe: s.give_item(worker, "syringe")
	var seeker: Dictionary = s.actors[2]
	seeker.wants_revive = true
	seeker.job = "Firefighter"
	seeker.original_human = true
	seeker.human_skills = ["axe_proficiency"]
	s.rebuild_geography_index()
	s.reindex()
	s._reset_npc_runtime()
	s.configure_simulation_levels(mode)
	s.prepare("specialists" if grant else "control")
	s.advance_steps(600)
	var label := " mode=%d grant=%s syringe=%s" % [mode, grant, syringe]
	_check(s.has_skill(worker, "lab_experience") == grant, "Normal lab purchase" + label)
	_check(s.metrics.revivals == int(grant and syringe) and seeker.human == (grant and syringe),
		"Only the trained, equipped assistant revives" + label)
	_check(s.audit().is_empty() and s.population_errors().is_empty(), "Medical accounting" + label)
