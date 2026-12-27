extends SceneTree

const Fixture = preload("res://tests/neighbourhood_fixture.gd")
const Counters = preload("res://scripts/performance_counters.gd")
const Scheduler = preload("res://scripts/npc_utility/scheduler.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const SAVE := "user://deadline-clock.json"
const COPY := "user://fixed-clock.json"

class Probe extends Fixture:
	var stops: Array[int] = []
	var wakes: Array[int] = []

	func _init() -> void:
		performance_counters = Counters.new()
		rest_finished.connect(_record_wake)

	func _record_wake() -> void:
		wakes.append(clock_step)

	func _clock_step() -> void:
		super._clock_step()
		stops.append(clock_step)

	func roll_attack_hit(_hit: float) -> bool:
		return true

var checks := 0
var failures := 0


func _initialize() -> void:
	_tickets()
	_bounds()
	_combat()
	_death()
	_cycles()
	_sleep_save()
	_midnight()
	_follow_ups()
	_travel()
	print("Deadline clock: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok


func _city(aware: bool, zombies := 0, jobs := []) -> Probe:
	var s := Probe.new()
	s.deadline_aware = aware
	s.setup(41, jobs, zombies, "street")
	s.player().inside = false
	s.neighbourhood.interval_minutes = 17
	return s


func _compare(a: Probe, b: Probe, label: String) -> void:
	_check(a.clock_step == b.clock_step and is_equal_approx(a.clock_fraction, b.clock_fraction)
		and a.minute == b.minute and a.resting == b.resting and a.wakes == b.wakes, label + " clock and wake steps")
	_check(a.trace == b.trace and a.turns == b.turns and a.npc_cursor == b.npc_cursor
		and a.npc_schedule._due == b.npc_schedule._due, label + " ordered commands and tickets")
	_check(a.population_errors().is_empty() and b.population_errors().is_empty(), label + " conservation")
	_check(a.save_to(COPY) == OK and b.save_to(SAVE) == OK
		and JSON.parse_string(FileAccess.get_file_as_string(COPY)) == JSON.parse_string(FileAccess.get_file_as_string(SAVE)),
		label + " every saved value including events, AP, RNG and deferred clocks")


func _tickets() -> void:
	var q := Scheduler.new()
	q.add(3, 700)
	q.add(2, 80)
	q.add(4, 80)
	q.add(1, 20)
	q.add(1, 700)
	q.cancel(2)
	_check(q.next_after(0) == 80 and q.next_after(80) == 700, "Replacing the earliest and cancelling a shared ticket")
	_check(q.take(80) == [4] and q.next_after(80) == 700 and q.take(700) == [1, 3]
		and q.next_after(0) == -1, "Sorted dispatch removes the bucket exactly once")
	q.add(2, 500)
	q.clear()
	_check(q.next_after(0) == -1, "No deadlines survive a reset")


func _bounds() -> void:
	var s := _city(true)
	s.begin()
	s.player().busy_until = s.now() + 1.25
	s.retain_simulation_detail(Fixture.SITE, 41)
	s.advance_steps(100)
	_check(s.stops == [4813, 4841, 4900], "Fractional action completion, timed demotion and caller limit")
	_check(s.blocks[Fixture.SITE].last_simulated_step == 4840, "Demotion sees the last completed step")
	_check(s.performance_counters.skipped_steps == 97 and s.performance_counters.clock_steps == 100,
		"Skipped empty steps count towards elapsed simulation time")
	var target := s.clock_step + 237
	_check(s.advance_budgeted(target, 1000000, 67) == 170 and s.clock_step == target - 170,
		"Advance cap applies to logical steps")
	var left := s.advance_budgeted(target, 0, 170)
	_check(left > 0 and left < 170 and s.clock_step + left == target, "A zero budget yields after the first stop")
	s.advance_steps(left)
	s.player().ap = 49
	s.begin_sleep()
	s.rest_end_step = s.clock_step + 23
	var remaining := s.elapse_sleep(1.0, 8000, func(): return true)
	_check(remaining == 1.0 and s.clock_step == target, "Stop before dispatch retains the backlog")
	_check(s.elapse_budgeted(remaining, 1000000) == 0.0 and s.wakes == [target + 23] and s.player().ap == 49,
		"Hard timeout discards the unused accelerated time")


func _combat() -> void:
	for sleep in [false, true]:
		var fixed := _city(false, 1)
		var fast := _city(true, 1)
		for s in [fixed, fast]:
			var z: Dictionary = s.actors[1]
			z.x = 0 if sleep else 1
			z.y = 0
			z.next_think = 498.7
			s.player().ap = 49
			s.player().hp = 1
			s.begin(true, Vector3i(3, 5, 10))
			_check(s.npc_in_detail(z), "Threat is under utility AI")
			var error: String = s.begin_sleep() if sleep else s.begin_rest(1)
			_check(error.is_empty(), "Begin recovery")
			s.elapse_budgeted(3.0, 1000000)
			if sleep:
				_check(s.player().down and s.metrics.deaths == 1 and s.wakes == [5280]
					and s.player().ap == 50, "Lethal attack during sleep waits for readiness after the last AP")
			else:
				_check(z.last_action == "move" and s.threats() and s.wakes == [4987]
					and "interrupted" in s.last_rest_notice, "An approaching zombie interrupts rest on contact")
		_compare(fixed, fast, "Combat")


func _death() -> void:
	for debt in [false, true]:
		var fixed := _city(false)
		var fast := _city(true)
		for s in [fixed, fast]:
			s.begin()
			s.advance_steps(57)
			s.player().ap = -1 if debt else 50
			s.die(s.player())
			s.accelerated_sleep = true
			_check(s.time_speed() == 32.0, "Death speed independent of optional sleep acceleration")
			var ready := 5400 if debt else 5150
			s.elapse((ready - s.clock_step) / 320.0 + 0.25)
			_check(s.clock_step == ready + 2 and is_equal_approx(s.clock_fraction, 0.5)
				and s.time_speed() == 1.0 and s.act("stand").ok, "Change rate at readiness or positive AP, then stand")
		_compare(fixed, fast, "Death recovery")


func _cycles() -> void:
	var fixed := _city(false)
	var fast := _city(true)
	for s in [fixed, fast]:
		s.begin()
		for ap in [-2, 48, 0]:
			s.player().ap = ap
			var end: int = s.clock_step + (50 - ap) * 300
			s.accelerated_sleep = s.deadline_aware and ap != -2
			s.begin_sleep()
			_check(s.time_speed() == (64.0 if s.accelerated_sleep else 32.0), "Independent sleep rate")
			s.elapse_budgeted(0.013, 1000000)
			s.elapse_budgeted(60.0, 1000000)
			_check(s.clock_step == end and s.clock_fraction == 0.0 and not s.resting and s.player().ap == 50,
				"Full sleep repays debt and stops on its AP boundary")
		s.player().ap = 31
		s.begin_rest(10)
		_check(s.time_speed() == 8.0, "Rest rate unchanged")
		s.elapse_budgeted(40.0, 1000000)
		_check(s.wakes.size() == 4 and s.player().ap == 41 and not s.resting, "One finish per sleep and rest")
	_compare(fixed, fast, "Repeated recovery")


func _sleep_save() -> void:
	var fixed := _city(false)
	fixed.begin(false)
	# Populate the same lazy descriptions that load_from fills on reload.
	for b in fixed.blocks: fixed.ensure_descriptions(b)
	fixed.player().ap = 42
	fixed.begin_sleep()
	fixed.elapse_budgeted(1.001, 1000000)
	var fast := Probe.new()
	fast.configure_simulation_levels(Levels.Mode.LEGACY)
	fast.deadline_aware = true
	if not _check(fixed.sleeping and fixed.save_to(SAVE) == OK and fast.load_from(SAVE).is_empty(),
			"Load a fixed-step LEGACY save during sleep"): return
	_check(not fast.resting and not fast.sleeping and fast.player().ap == 43
		and fast.clock_fraction == fixed.clock_fraction and fast.time_speed() == 1.0,
		"Loading preserves AP and elapsed time while ending the sleep session")
	# A load stops recovery silently. Match that state in the reference.
	fixed.resting = false
	fixed.sleeping = false
	for s in [fixed, fast]:
		s.begin_sleep()
		s.elapse_budgeted(9.0, 1000000)
		_check(s.wakes == [7200] and s.player().ap == 50, "Resume from saved AP with no extra grant")
	_compare(fixed, fast, "LEGACY save")


func _midnight() -> void:
	var fixed := _city(false, 48, ["Medic"])
	var fast := _city(true, 48, ["Medic"])
	for s in [fixed, fast]:
		s.clock_step = 14117
		s.minute = 1411
		for a: Dictionary in s.actors:
			a.tagged_until = 1440
			a.tagged_skills = ["construction"]
			if a.id > 1:
				a.down = true
				a.hp = 0
				a.dormant = true
				if a.id % 2 == 0:
					a.x = 1
					a.y = 0
		var medic: Dictionary = s.actors[1]
		medic.x = 0
		medic.y = 0
		medic.inside = true
		medic.ap = 48
		medic.recovery_mode = "sleep"
		s.begin(true, Vector3i(1, 1, 2))
		s.retain_simulation_detail(Fixture.SITE, 283)
		s.advance_steps(282)
		_check(s.turns == 0 and s.npc_schedule.next_after(s.clock_step) == 14400,
			"Recovery ticket waits for shared midnight grant")
		s.advance_steps(1)
		_check(s.turns == 1 and medic.recovery_mode == "" and not s.npc_in_detail(s.actors[3]),
			"Expiry, reanimation and doubled AP precede dispatch")
		_check(s.actors.all(func(a): return a.tagged_until == 0 and a.tagged_skills.is_empty())
			and s.actors.any(func(a): return a.down and not a.dormant and s.npc_in_detail(a))
			and s.actors.any(func(a): return a.down and not a.dormant and not s.npc_in_detail(a)),
			"Daily DNA reset and both detailed and deferred reanimation")
		s.advance_steps(711)
	_compare(fixed, fast, "Midnight")


func _follow_ups() -> void:
	for strategic in [false, true]:
		var fixed := _city(false, 1, ["Private"])
		var fast := _city(true, 1, ["Private"])
		for s in [fixed, fast]:
			s.begin(true, Vector3i.ZERO if strategic else Fixture.RADII)
			var assessment := 6000 if strategic else 4930
			s.advance_steps(assessment - s.clock_step)
			var work: Array = s.strategic.save_work() if strategic else s.neighbourhood.save_work()
			if not _check(work.size() == 1 and work[0][0] == Fixture.SITE, "Combat schedules a follow-up"): return
			s.advance_steps(120)
			_check(s.stops.has(work[0][1]) and s.trace.any(func(t): return t[0] == work[0][1]),
				"Combat resumes at the scheduled follow-up before the next assessment")
		_compare(fixed, fast, "Strategic" if strategic else "Neighbourhood")


func _travel() -> void:
	var fixed := _city(false, 4)
	var hospital := fixed.block_at(14, 5)
	hospital.type = "hospital"
	fixed.initialize_block(hospital)
	fixed.rebuild_geography_index()
	for a in fixed.actors: a.next_think = 481.0
	for b in fixed.blocks: fixed.ensure_descriptions(b)
	fixed.begin(true, Vector3i.ZERO)
	fixed.advance_steps(1207)
	fixed.elapse(0.037)
	var fast := Probe.new()
	fast.deadline_aware = true
	fast.neighbourhood.interval_minutes = 17
	fast.configure_simulation_levels(Levels.Mode.HYBRID, Vector3i.ZERO)
	if not _check(fixed.world_events.next_step() == 6150 and fixed.save_to(SAVE) == OK
			and fast.load_from(SAVE).is_empty() and fast.clock_fraction == fixed.clock_fraction,
			"Restore a fractional clock mid-trip"): return
	fixed.trace.clear()
	fixed.advance_steps(9500)
	for n in [3, 91, 4766, 4640]: fast.advance_steps(n)
	_check(fast.stops.has(6150) and fast.trace.any(func(t): return t[0] == 6150 and t[2] == "move"),
		"Travellers move on the event deadline between suburb and neighbourhood assessments")
	_compare(fixed, fast, "Event save continuation")
