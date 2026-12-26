extends SceneTree

const Fixture = preload("res://tests/neighbourhood_fixture.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const SITE := Fixture.SITE
const SAVE := "user://neighbourhood-test.json"
var checks := 0
var failures := 0


func _initialize() -> void:
	_intervals()
	_breach()
	_buildings()
	_treatment()
	_brain_rot()
	_standing()
	_movement()
	_handoff()
	_continuation()
	print("Neighbourhood: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _audit(s: Fixture) -> void:
	_check(not s.illegal and s.turns == 0 and s.population_errors().is_empty(), "Legal commits and conserved population without detailed decisions")
	for a: Dictionary in s.actors:
		if a.id > 0 and not s.npc_in_detail(a):
			_check(s.npc_schedule.due_step(a.id) == -1, "Inactive actor has no detailed ticket")


func _intervals() -> void:
	for value in [8, 15, 20, 35]:
		var s := Fixture.new()
		s.setup(23, ["Consumer", "Consumer"], 0, "office")
		s.actors[2].x = 15
		s.blocks[SITE].doors = false
		s.neighbourhood.interval_minutes = value
		s.begin(true, Vector3i(0, 0, 8))
		var interval := clampi(value, 10, 30)
		s.advance_steps(interval * 10 - 1)
		_check(s.neighbourhood.interval_minutes == interval and s.trace.is_empty(), "Configurable boundary and clamps")
		s.advance_steps(1)
		_check(s.blocks[SITE].doors and s.commands == {"close":1} and s.actors[2].ap == 50 and s.actors[2].x == 15,
			"Only neighbourhood actions run at the boundary")
		_audit(s)
	var s := Fixture.new()
	s.setup(79, ["Consumer", "Consumer", "Private"], 0, "hospital")
	s.actors[1].busy_until = 495.1
	s.actors[2].ap = -2
	s.actors[3].next_think = 510.0
	s.blocks[SITE].doors = false
	s.begin()
	s.advance(15)
	_check(s.trace.is_empty() and not s.blocks[SITE].doors and s.actors[2].recovery_mode == "sleep",
		"Busy, sleeping in AP debt and not-yet-due actors cannot contribute")
	s.advance(15)
	_check(s.commands == {"close":1} and s.actors[2].ap == 0, "Only one worker closes the door and the sleeper gets one doubled refill")
	_audit(s)


func _breach() -> void:
	var s := Fixture.new()
	s.setup(41, ["Private"], 1, "hospital")
	var b: Dictionary = s.blocks[SITE]
	var z: Dictionary = s.actors[2]
	var human: Dictionary = s.actors[1]
	human.next_think = 1000
	s.set_barricade_strength(b, 2)
	z.memory = SITE
	z.memory_until = 800
	s.begin()
	var state: int = s.rng.state
	s.advance(90)
	var entered := -1
	var legal := true
	for event in s.trace:
		match event[2]:
			"break": legal = legal and not event[5] and event[6] > 0 and entered < 0
			"enter":
				legal = legal and event[6] == 0 and event[7] and event[8] == 2
				entered = event[0]
			"attack": legal = legal and event[5] and entered > 0 and event[0] > entered and event[3] == 1
	_check(legal and entered > 0 and s.metrics.attacks > 0 and s.commands.has("break"), "No attacks through walls, entry pays for Memories before combat")
	_check(not b.doors and s.rng.state == state and s.simulation_levels.save_history().timed.is_empty(),
		"An abstract siege uses its own stream and does not force detailed turns")
	_check(human.hp < 50 and is_same(human, s.actors[1]) and z.xp > 0, "The actual victim and attacker receive damage and experience")
	_audit(s)
	s = Fixture.new()
	s.setup(41, ["Private"], 1, "office")
	s.actors[2].zombie_skills = []
	s.begin()
	s.advance(30)
	_check(not s.commands.has("enter") and not s.commands.has("attack") and s.actors[1].hp == 50, "Closed doors stop an untrained attacker")
	_audit(s)
	s = Fixture.new()
	s.setup(41, ["Private"], 1, "office")
	s.actors[2].inside = true
	var gun := s.item_kind(s.actors[1], "pistol")
	var uid: int = gun.uid
	gun.ammo = 0
	var allocator := s.next_item_id
	s.begin()
	s.advance(15)
	_check(s.commands.has("reload") and s.item_kind(s.actors[1], "pistol_clip").is_empty() and gun.ammo == 6,
		"Reload consumes the owner's magazine")
	s.advance(15)
	_check(s.next_item_id == allocator and gun.ammo < 6 and is_same(gun, s.item_by_uid(s.actors[1], uid)), "Shots use only the original gun and ammo")
	_audit(s)


func _buildings() -> void:
	var s := Fixture.new()
	s.setup(41, ["Consumer"], 0, "bank")
	var b: Dictionary = s.blocks[SITE]
	var a: Dictionary = s.actors[1]
	b.generator = true
	b.generator_hp = 2
	b.ruin = 3
	b.ransack_hits = 5
	b.ruined_at = s.minute - 3 * 1440
	a.human_skills.append("construction")
	s.give_item(a, "fuel_can")
	s.begin()
	s.advance(15)
	_check(b.ruin == 3 and not s.powered(b) and s.trace.is_empty(), "Neither dark structural repair nor generator repair can bypass tools")
	s.give_item(a, "toolbox")
	var tool := s.item_kind(a, "toolbox")
	s.advance(24)
	_check(s.trace.map(func(e): return e[2]) == ["repair_generator", "repair_generator", "fuel", "repair"]
		and s.trace.back()[8] == 4 and a.ap == 43, "Generator and fuel precede the three-day repair, with full AP costs")
	_check(s.powered(b) and b.ruin == 0 and b.ransack_hits == 0 and is_same(s.item_kind(a, "toolbox"), tool)
		and s.item_kind(a, "fuel_can").is_empty(), "Generator and building retain condition and tools survive")
	s.advance(60)
	_check(s.barricade_strength(b) == 10, "No overbuilding without a reachable ingress")
	_audit(s)
	s = Fixture.new()
	s.setup(41, ["Consumer"], 0, "office")
	s.give_item(s.actors[1], "length_of_pipe")
	s.begin()
	s.advance(30)
	_check(s.barricade_strength(s.blocks[SITE]) == 1 and s.item_kind(s.actors[1], "length_of_pipe").is_empty(),
		"Only one loose barricade from one pipe")
	s = Fixture.new()
	s.setup(79, [], 2, "office")
	b = s.blocks[SITE]
	b.generator = true
	b.generator_hp = 1
	b.fuel_until = 700
	for z in s.actors.slice(1): z.inside = true
	s.begin()
	s.advance(60)
	var order: Array = s.trace.map(func(e): return e[2])
	_check(not b.generator and b.fuel_until == 0 and b.ruin == 3 and order.find("destroy_generator") < order.find("ransack")
		and order.count("ransack") == 5 and order.rfind("ransack") < order.find("ruin"), "Destroy power before five ransacks and ruin")
	_audit(s)
	s = Fixture.new()
	s.setup(23, ["Consumer"], 1, "junkyard")
	s.give_item(s.actors[1], "portable_generator")
	s.actors[2].inside = true
	s.actors[2].busy_until = 496
	s.actors[1].next_think = 510
	s.begin()
	s.advance(45)
	_check(not s.commands.has("ransack") and not s.commands.has("generator") and not s.commands.has("close"), "Junkyard restrictions survive collective work")
	_audit(s)


func _treatment() -> void:
	var s := Fixture.new()
	s.setup(23, ["Doctor", "Private"], 0, "hospital")
	var doctor: Dictionary = s.actors[1]
	var patient: Dictionary = s.actors[2]
	s.blocks[SITE].generator = true
	s.blocks[SITE].fuel_until = 500
	doctor.human_skills.append_array(["first_aid", "surgery"])
	patient.infected = true
	patient.hp = 26
	s.begin()
	s.advance(15)
	_check(patient.hp == 41 and not patient.infected and doctor.xp == 5 and doctor.inventory.size() == 1,
		"Actual surgeon and kit earn support XP and powered healing")
	s = Fixture.new()
	s.setup(23, ["NecroTech Lab Assistant"], 2, "cemetery")
	s.set_graffiti(s.blocks[SITE], "Revive point", true)
	doctor = s.actors[1]
	doctor.human_skills.append("lab_experience")
	s.give_item(doctor, "syringe")
	for z in s.actors.slice(2):
		z.wants_revive = true
		z.human_skills = ["free_running"]
		z.prefers_undead = false
	patient = s.actors[2]
	s.begin()
	s.advance(15)
	_check(s.commands == {"extract":1} and not patient.human and patient.tagged_until == 1440, "Preference alone gives no medical knowledge")
	s.advance(3)
	_check(s.metrics.revivals == 1 and patient.down and patient.human and not patient.wants_revive and patient.hp == 0
		and s.item_kind(doctor, "syringe").is_empty() and doctor.xp == 14, "One sample and one syringe revive the identified patient")
	s.advance(4)
	_check(patient.down and patient.ap == 50, "Five-minute treatment deadline cannot be shortened")
	s.advance(2)
	_check(not patient.down and patient.hp == 25 and patient.ap == 40 and not s.actors[3].human and s.metrics.revivals == 1,
		"Only the injected ID pays to stand and returns at half HP")
	_audit(s)


func _brain_rot() -> void:
	for powered in [false, true]:
		var s := Fixture.new()
		s.setup(113, ["NecroTech Lab Assistant"], 1, "necrotech_lab")
		var b: Dictionary = s.blocks[SITE]
		b.generator = true
		b.fuel_until = 496 if powered else 495
		var worker: Dictionary = s.actors[1]
		worker.human_skills.append_array(["lab_experience", "necronet"])
		s.give_item(worker, "syringe")
		var z: Dictionary = s.actors[2]
		z.inside = true
		z.zombie_skills.append("brain_rot")
		z.tagged_until = 1440
		z.tagged_skills = ["free_running"]
		z.wants_revive = true
		s.begin()
		s.advance(15)
		_check(z.human == powered and worker.ap == (40 if powered else 50)
			and s.item_kind(worker, "syringe").is_empty() == powered, "Brain Rot requires lab power on the exact step, access and ten AP")
		_audit(s)


func _standing() -> void:
	var s := Fixture.new()
	s.setup(23, [], 2, "office")
	var z: Dictionary = s.actors[1]
	s.die(z, 5)
	z.zombie_skills.append("ankle_grab")
	z.ap = 5
	var other: Dictionary = s.actors[2]
	other.down = true
	other.dormant = true
	other.hp = 0
	s.begin()
	s.advance_steps(299)
	_check(z.down and z.headshot == 5 and other.dormant, "Neither the injured nor the dormant stand early")
	s.advance_steps(1)
	_check(not z.down and z.ap == 0 and z.hp == 50 and z.headshot == 0 and z.recovery_mode == "exhausted_rest"
		and other.dormant, "Refill precedes affordable Ankle Grab plus Headshot, then exhaustion")
	_audit(s)
	s.clock_step = Fixture.DAY_STEPS - 1
	s.minute = 1439
	s.configure_simulation_levels(Levels.Mode.HYBRID, Fixture.RADII)
	while s.abstract_rng(SITE, Fixture.DAY_STEPS, "reanimation", other.id).randf() >= Fixture.C.DAILY_REANIMATION_CHANCE:
		s.world_seed += 1
	s.advance_steps(1)
	var due := s._npc_due(other)
	_check(not other.dormant and other.down and due > s.clock_step, "Midnight stirs the actual body without an instant stand")
	s.advance_steps(due - s.clock_step - 1)
	_check(other.down, "The individual rolled delay applies in the neighbourhood")
	s.advance_steps(151)
	_check(not other.down and other.hp == 50, "Eligible stirred body stands by the next assessment")
	_audit(s)
	s = Fixture.new()
	s.setup(23, ["NecroTech Lab Assistant"], 0, "office")
	s.actors[1].xp = s.skill_cost(s.actors[1], "lab_experience")
	s.begin()
	s.advance(15)
	_check(s.has_skill(s.actors[1], "lab_experience") and s.actors[1].xp == 0 and s.actors[1].npc_purchases == 1,
		"Shared progression buys the technician's own next skill")


func _movement() -> void:
	var s := Fixture.new()
	s.setup(23, ["Consumer"], 0, "hospital")
	var a: Dictionary = s.actors[1]
	a.x -= 1
	a.inside = false
	s.begin()
	s.advance(15)
	_check(s.current_block(a).id == SITE and not a.inside and a.home == SITE and a.ap == 49
		and s.trace.size() == 1, "A shelter move cannot also act in a later block in the same round")
	s.advance(15)
	_check(a.inside and a.ap == 49 and s.commands == {"move":1, "enter":1}, "A new assessment can enter the selected refuge")
	_audit(s)
	s = Fixture.new()
	s.setup(23, ["Consumer"], 0, "hospital")
	a = s.actors[1]
	a.x += 1
	a.inside = false
	s.begin(true, Vector3i(8, 8, 10))
	s.advance(15)
	_check(s.npc_in_detail(a) and s.npc_schedule.due_step(a.id) >= s.clock_step + 10 and s.population_errors().is_empty(),
		"Crossing into ACTIVE grants one ticket after the move cooldown")
	s.advance(1)
	_check(s.turns == 1, "Exactly one detailed turn on materialization")


func _handoff() -> void:
	# An actual contact trail can promote a block in the middle of triage.
	var s := Fixture.new()
	s.setup(41, ["NecroTech Lab Assistant", "Private"], 1, "hospital")
	var tracker: Dictionary = s.actors[3]
	tracker.inside = true
	tracker.zombie_skills.append("scent_trail")
	s.begin()
	s.advance(15)
	_check(s.commands == {"extract":1} and tracker.trail_from == 1 and s.npc_in_detail(tracker)
		and s.neighbourhood.save_work().is_empty(), "A contact trail ends the collective round immediately")
	_check(s.npc_schedule.due_step(1) >= s.clock_step + 10 and s.npc_schedule.due_step(2) > s.clock_step
		and s.npc_schedule.due_step(3) > s.clock_step and s.population_errors().is_empty(),
		"Only future tickets after mid-round activation, including the technician's cooldown")
	s = Fixture.new()
	s.setup(41, ["Private"], 1, "hospital")
	s.actors[2].inside = true
	s.player().x = 1
	s.player().y = 5
	s.begin(true, Vector3i(0, 0, 7))
	s.advance(15)
	_check(not s.neighbourhood.save_work().is_empty(), "An ordinary fight schedules a block follow-up")
	_check(s.act("move", -1, {"dx":-1, "dy":0}).ok and s.neighbourhood.save_work().is_empty()
		and s.simulation_levels.level_at(SITE) == Levels.Level.STRATEGIC, "Leaving the ring cancels the old block's next round")
	var attacks: int = s.metrics.attacks
	s.advance(20)
	_check(s.metrics.attacks == attacks and s.population_errors().is_empty(), "Strategic time cannot finish a suspended fight")


func _continuation() -> void:
	var s := Fixture.new()
	s.setup(127, ["Private"], 1, "hospital")
	s.actors[2].inside = true
	for b in s.blocks: s.ensure_descriptions(b)
	s.begin()
	s.advance_steps(154)
	var work := s.neighbourhood.save_work()
	_check(not work.is_empty() and s.save_to(SAVE) == OK, "Save a partial fight between block rounds")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	var loaded := Fixture.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID, Fixture.RADII)
	_check(loaded.load_from(SAVE).is_empty() and loaded.neighbourhood.save_work() == work, "Restore sparse future work")
	s.trace.clear()
	s.advance_steps(800)
	for count in [1, 5, 200, 594]: loaded.advance_steps(count)
	_check(s.trace == loaded.trace and s.actors == loaded.actors and s.blocks == loaded.blocks and s.metrics == loaded.metrics
		and s.rng.state == loaded.rng.state, "Identical seeded continuation with irregular chunking and load")
	_audit(loaded)
	var fallback := Fixture.new()
	fallback.configure_simulation_levels(Levels.Mode.LEGACY)
	_check(fallback.load_from(SAVE).is_empty() and fallback.neighbourhood.save_work().is_empty()
		and fallback.npc_schedule.due_step(1) > fallback.clock_step, "LEGACY drops follow-ups and restores individual tickets")
	loaded.load_from(SAVE)
	loaded.retain_simulation_detail(SITE, 50)
	_check(loaded.neighbourhood.save_work().is_empty() and loaded.npc_schedule.due_step(1) > loaded.clock_step,
		"Promotion cancels pending collective rounds")
	var before := loaded.player()
	for bad in [null, "bad", [[SITE, 4950]], [[SITE, 4961]], [[SITE, 5000]], [[-1, 4960]], [[256, 4960]], [[SITE, 4960], [SITE, 4960]]]:
		data.neighbourhood_work = bad
		_write(data)
		_check(not loaded.load_from(SAVE).is_empty() and is_same(loaded.player(), before), "Reject corrupt work atomically")
	data.erase("neighbourhood_work")
	data.version = 6
	_write(data)
	_check(loaded.load_from(SAVE).is_empty() and loaded.neighbourhood.save_work().is_empty() and loaded.clock_step == 4954,
		"v6 starts without inventing past rounds")


func _write(data: Dictionary) -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()
