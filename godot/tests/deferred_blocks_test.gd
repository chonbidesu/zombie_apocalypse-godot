extends SceneTree

const Sim = preload("res://scripts/simulation.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const DAY := Sim.DAY_STEPS
const FAR := 45
const NEAR := 44
const RADII := Vector3i(0, 0, 4)
const SAVE := "user://deferred-blocks.json"

class Probe extends Sim:
	var midnight_ap := []
	var turns := []
	var time_only := false

	func _collective_work() -> void:
		if not time_only: super._collective_work()

	func _daily_reset(a: Dictionary, step: int, site: int = -1) -> void:
		if a.id == 1: midnight_ap.append([step, a.ap])
		super._daily_reset(a, step, site)

	func _npc_turn(a: Dictionary) -> int:
		turns.append([clock_step, a.id, a.ap])
		return 0

var checks := 0
var failures := 0


func _initialize() -> void:
	_chronology()
	_continuation()
	_transitions()
	_quiet_site()
	_buildings()
	print("Deferred blocks: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok


# Model a clock owner that has not yet visited these inactive blocks.
func _set_clock(s: Probe, step: int) -> void:
	s.clock_step = step
	s.minute = step / 10


func _city() -> Probe:
	var s := Probe.new()
	s.configure_simulation_levels(Levels.Mode.LEGACY)
	s.start(4815)
	_set_clock(s, DAY - 1)
	for a: Dictionary in s.actors:
		a.x = 0 if a.id == 0 else 4 + a.id % 2
		a.y = 0 if a.id == 0 else 4
		a.inside = a.id == 1
		if a.id > 0:
			a.tagged_until = 1440
			a.tagged_skills = ["construction"]
	s.actors[1].ap = -120
	s.actors[2].ap = -202
	s.actors[3].ap = 49
	s.actors[3].busy_until = 1441.25
	s.actors[3].hostile_to_player_until = 1441
	s.actors[3].speech_until = 1441.0
	s.actors[3].request_after["0"] = 1450
	s.reindex()
	s.configure_simulation_levels(Levels.Mode.HYBRID, RADII)
	s._reset_npc_runtime()
	return s


func _chronology() -> void:
	var immediate := _city()
	var deferred := _city()
	var split := _city()
	var state: int = immediate.rng.state
	var end := DAY * 4 + 300
	_check(immediate.simulation_levels.level_at(FAR) == Levels.Level.STRATEGIC
		and immediate.simulation_levels.level_at(NEAR) == Levels.Level.NEIGHBOURHOOD, "Both inactive levels covered")
	# Both inactive levels now dispatch actions. Isolate the immediate clock
	# so this still compares AP, daily resets and deferred reanimation only.
	immediate.time_only = true
	immediate.advance_steps(end - immediate.clock_step)
	_set_clock(deferred, end)
	_set_clock(split, end)
	for site in [NEAR, FAR]:
		_check(deferred.advance_inactive_block(site, end), "Multi-day catch-up")
	for step in [DAY, DAY + 1, DAY + 299, DAY + 300, 2 * DAY - 1, 3 * DAY, end]:
		for site in [FAR, NEAR]:
			_check(split.advance_inactive_block(site, step), "Reversed site order, irregular intervals")
		if step == DAY:
			_check(split.actors[1].ap == -118 and split.actors[2].ap == -201 and split.actors[3].ap == 50,
				"One shared refill at midnight, including doubled sleep, cap and debt")
			_check(split.actors[3].tagged_skills.is_empty() and split.actors[3].tagged_until == 0,
				"Daily sample clears on the boundary")
	_check(deferred.midnight_ap == [[DAY, -120], [2 * DAY, -24], [3 * DAY, 50], [4 * DAY, 50]],
		"Each daily reset sees all earlier grants and precedes its own refill")
	_check(deferred.actors[2].ap == -56 and deferred.actors[1].ap == 50 and not deferred.npc_is_offline(deferred.actors[1]),
		"Exhausted rest continues while the sleeper reaches its recovery target")
	for s in [immediate, deferred, split]:
		_check(s.actors == immediate.actors and s.rng.state == state and s.turns.is_empty(),
			"Same exact records and untouched detailed RNG without replayed turns")
		_check(s.population_errors().is_empty() and s.population_registry.counts() == immediate.population_registry.counts(),
			"Reanimation updates the existing population in place")
		_check(s.population_registry.counts().downed > 0 and s.population_registry.counts().dormant > 0,
			"Some bodies stir and others remain dormant")
		var before: Array = s.actors.duplicate(true)
		for site in [FAR, NEAR]: s.advance_inactive_block(site, end)
		_check(before == s.actors, "Periodic work and repeated catch-up never stack")
		var a: Dictionary = s.actors[3]
		_check(not s.hostile_survivor(a) and a.speech_until <= s.now() and a.busy_until == 1441.25
			and a.request_after["0"] == 1450 and a.request_after["0"] < s.minute, "Absolute effects expire without rewriting history")
	_check(not split.advance_inactive_block(-1, end) and not split.advance_inactive_block(0, end)
		and not split.advance_inactive_block(FAR, end - 1) and not split.advance_inactive_block(FAR, end + 1)
		and split.blocks[FAR].last_simulated_step == end, "Reject invalid, active, past and future requests")
	for id in range(18, deferred.actors.size()):
		var body: Dictionary = deferred.actors[id]
		var expected := 0
		for day in range(1, 5):
			var stream := deferred.abstract_rng(deferred.current_block(body).id, day * DAY, "reanimation", id)
			if stream.randf() >= Sim.C.DAILY_REANIMATION_CHANCE: continue
			expected = day * DAY + stream.randi_range(10, 600)
			break
		_check(body.down and body.dormant == (expected == 0) and deferred._npc_due(body) == expected
			and deferred.npc_schedule.due_step(id) == -1, "First successful midnight fixes the true deadline for %d" % id)


func _continuation() -> void:
	var s := _city()
	_set_clock(s, 3 * DAY + 47)
	s.advance_inactive_block(FAR, DAY + 300)
	var loaded := Probe.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, RADII)
	if not _check(s.save_to(SAVE) == OK and loaded.load_from(SAVE).is_empty(), "Save and load partial catch-up"): return
	loaded.reindex()
	_check(loaded.blocks[FAR].last_simulated_step == DAY + 300 and loaded.blocks[NEAR].last_simulated_step == DAY - 1
		and loaded.blocks[0].last_simulated_step == s.clock_step, "Independent block clocks survive")
	var fallback := Probe.new()
	fallback.configure_simulation_levels(Levels.Mode.LEGACY)
	if not _check(fallback.load_from(SAVE).is_empty(), "LEGACY can take over a deferred save"): return
	var expanded := Probe.new()
	expanded.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i(6, 6, 6))
	_check(expanded.load_from(SAVE).is_empty() and expanded.npc_in_detail(expanded.actors[1])
		and expanded.actors == fallback.actors and expanded.rng.state == fallback.rng.state,
		"A wider radius settles the same outstanding intervals before activating")
	for sim in [s, loaded]:
		for site in [NEAR, FAR]: sim.advance_inactive_block(site, sim.clock_step)
		_check(sim.actors[2].ap == fallback.actors[2].ap and sim.population_registry.counts() == fallback.population_registry.counts(),
			"Fallback settles outstanding effects before citywide scheduling")
		sim.advance_steps(DAY)
		sim.retain_simulation_detail(FAR, 50)
		# A day's coordinated travel can leave only sleepers at FAR.
		# Also exercise promotion wherever its first resident actually went.
		sim.retain_simulation_detail(sim.current_block(sim.actors[1]).id, 50)
		sim.advance_steps(60)
	_check(s.actors == loaded.actors and s.rng.state == loaded.rng.state and not s.turns.is_empty()
		and s.world_events.data() == loaded.world_events.data()
		and s.turns == loaded.turns and loaded.population_errors().is_empty(), "Continuation matches through midnight, promotion and expiry")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var original := loaded.player()
	for bad in [null, "late", -1, 3.5, data.clock_step + 1]:
		data.blocks[FAR].last_simulated_step = bad
		_write(data)
		_check(not loaded.load_from(SAVE).is_empty() and is_same(original, loaded.player()), "Invalid timestamp is rejected atomically")
	s.save_to(SAVE)
	data = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	for b in data.blocks: b.erase("last_simulated_step")
	_write(data)
	_check(not loaded.load_from(SAVE).is_empty(), "Missing v6 block clock is invalid")
	data.version = 5
	_write(data)
	_check(loaded.load_from(SAVE).is_empty() and loaded.blocks[NEAR].last_simulated_step == s.clock_step
		and loaded.advance_inactive_block(NEAR, s.clock_step) and loaded.actors[2].ap == s.actors[2].ap,
		"v5 migrates at the saved clock without replaying earlier grants")


func _write(data: Dictionary) -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()


func _transitions() -> void:
	var s := _city()
	s.time_only = true
	s.retain_simulation_detail(FAR, 1)
	s.advance_steps(1)
	var a: Dictionary = s.actors[1]
	_check(not s.npc_in_detail(a) and a.ap == -118 and s.midnight_ap == [[DAY, -120]],
		"Expiry exactly at midnight gives the new owner one reset and one refill")
	s.retain_simulation_detail(FAR, 2)
	s.materialize_encounter(FAR)
	_check(a.ap == -118 and s.npc_schedule.due_step(3) >= DAY + 13, "Activation respects the fractional busy deadline")
	s.advance_steps(300)
	_check(a.ap == -116 and s.advance_inactive_block(FAR, s.clock_step) and a.ap == -116, "A second demotion cannot bank active time twice")
	_set_clock(s, DAY + 900)
	s.configure_simulation_levels(Levels.Mode.LEGACY)
	s.configure_simulation_levels(Levels.Mode.HYBRID, RADII)
	_check(a.ap == -112 and not s.npc_in_detail(a) and s.npc_schedule.due_step(1) == -1, "Live mode changes settle arrears once")
	# Arrive on a site that has had no residents since before midnight.
	var mover: Dictionary = s.actors[3]
	s.retain_simulation_detail(FAR, 20)
	var before: int = mover.ap
	_check(s._try(mover, "move", -1, {"dx":1, "dy":0}) and mover.ap == before - 1
		and s.advance_inactive_block(FAR + 1, s.clock_step) and mover.ap == before - 1, "Arrival gets no AP for time before occupancy")
	s.advance_steps(300)
	_check(mover.ap == before and s.population_errors().is_empty(), "New site owns exactly the next refill")


func _quiet_site() -> void:
	var s := _city()
	s.time_only = true
	# This capped, untagged resident has no daily work until the player returns.
	var resident: Dictionary = s.actors[3]
	resident.x = 8
	resident.ap = 50
	resident.tagged_skills.clear()
	resident.tagged_until = 0
	s.reindex()
	var site := s.current_block(resident)
	var start := s.clock_step
	s.advance_steps(2 * DAY)
	_check(site.last_simulated_step == start and resident.ap == 50, "A quiet occupied block can span two days untouched")
	s.retain_simulation_detail(site.id, 2)
	_check(site.last_simulated_step == s.clock_step and s._try(resident, "wait"), "Promotion closes the quiet interval before spending")
	resident.tagged_until = 4320
	resident.tagged_skills = ["construction"]
	s.advance_steps(1)
	_check(resident.ap == 50 and resident.tagged_skills.is_empty(), "Active midnight resolves a new sample and its refill")
	_check(s._try(s.actors[2], "wait") == false, "An inactive actor still in debt cannot spend AP")
	s.advance_steps(1)
	resident.tagged_until = 5760
	resident.tagged_skills = ["diagnosis"]
	s.advance_inactive_block(site.id, s.clock_step)
	_check(not s.npc_in_detail(resident) and resident.tagged_skills == ["diagnosis"], "Demotion cannot repeat an active midnight")
	var state: int = s.rng.state
	var roll := s.abstract_rng(site.id, DAY, "reanimation", resident.id).randi()
	_check(roll == s.abstract_rng(site.id, DAY, "reanimation", resident.id).randi()
		and roll != s.abstract_rng(site.id, DAY + DAY, "reanimation", resident.id).randi()
		and roll != s.abstract_rng(site.id, DAY, "other", resident.id).randi()
		and roll != s.abstract_rng(site.id, DAY, "reanimation", resident.id + 1).randi()
		and roll != s.abstract_rng(site.id + 1, DAY, "reanimation", resident.id).randi()
		and s.rng.state == state, "Time, purpose, actor and site partition abstract draws")


func _buildings() -> void:
	var s := _city()
	var site: Dictionary = s.blocks[FAR]
	site.fuel_until = 1440
	site.ruin = 3
	site.ruined_at = 1439
	var original := site.duplicate(true)
	_check(s.powered(site) and s.repair_cost(site) == 1, "Powered before expiry and newly ruined")
	_set_clock(s, 5 * DAY)
	s.advance_inactive_block(FAR, s.clock_step)
	_check(not s.powered(site) and not s.powered_at(site, 1440) and s.powered_at(site, 1439),
		"Fuel ends exactly on its deadline without removing the generator")
	_check(s.repair_cost_at(site, 2878) == 1 and s.repair_cost_at(site, 2879) == 2 and s.repair_cost(site) == 5,
		"Uncapped repair debt follows whole days since ruin, independent of midnight")
	original.last_simulated_step = s.clock_step
	_check(original == site and is_same(site, s.blocks[FAR]), "Only the clock changes on the authoritative block")
