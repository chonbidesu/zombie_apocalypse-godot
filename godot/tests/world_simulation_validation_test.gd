extends SceneTree
## Stage 10 adversarial cases. Keep all instrumentation on the owning thread.
const Fixture = preload("res://tests/neighbourhood_fixture.gd")
const Sim = preload("res://scripts/simulation.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Regions = preload("res://scripts/suburb_index.gd")
const SITE := Fixture.SITE
const SAVE := "user://stage10.json"
class Observer extends Fixture:
	var choice := []

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		if a.id == 1 and choice.is_empty():
			choice = [clock_step, command, target_id, data.duplicate(true)]
		super.execute(a, command, target_id, data)


var checks := 0
var failures := 0


func _initialize() -> void:
	for hybrid in [false, true]:
		_isolation(hybrid)
		_abandoned(hybrid)
		_horde(hybrid)
		_hidden(hybrid)
		_migrations(hybrid)
	_transitions()
	print("Stage 10: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok


func _audit(s: Fixture, count: int) -> void:
	_check(s.population_errors().is_empty() and s.actors.size() == count + 1
		and s.population_registry.counts().total == count and not s.illegal, "Roster, actions and tickets")


func _isolation(hybrid: bool) -> void:
	for jobs in [["Consumer"], ["Firefighter", "Doctor", "Private"]]:
		var s := Fixture.new()
		s.setup(23, jobs, 0, "hospital")
		var b: Dictionary = s.blocks[SITE]
		var a: Dictionary = s.actors[1]
		a.inside = false
		s.set_barricade_strength(b, 11)
		s.begin(hybrid, Vector3i.ZERO)
		var ap: int = a.ap
		_check(not s._try(a, "enter") and not a.inside and a.ap == ap, "No entry through heavy barricades")
		s.set_barricade_strength(b, 10)
		_check(s._try(a, "enter") and a.inside and a.ap < ap, "VSB permits paid entry")
		s.advance(1440)
		_check(s.metrics.deaths == 0 and s.metrics.revivals == 0 and s.metrics.npc_actions > 1,
			"Survivors work without a fabricated opponent")
		_audit(s, jobs.size())


func _abandoned(hybrid: bool) -> void:
	var s := Fixture.new()
	s.setup(23, [], 12, "hospital")
	for b in s.blocks:
		if b.x >= 10 or b.y >= 10: continue
		b.type = "hospital"
		s.initialize_block(b)
		b.ruin = 3
		b.ransack_hits = 5
		b.ruined_at = s.minute
	s.rebuild_geography_index()
	s.actors[1].wants_revive = true
	s.actors[1].prefers_undead = false
	s.actors[1].zombie_skills.append("brain_rot")
	s.begin(hybrid, Vector3i.ZERO)
	s.advance(1440)
	var index := Regions.new()
	index.rebuild(s)
	var row := index.statistics(s, index.by_site[SITE])
	_check(row.ruins == 100 and row.functional_resources == 0 and row.technicians == 0
		and s.metrics.revivals == 0 and not s.actors[1].human, "No phantom recovery without workers")
	_audit(s, 12)


func _horde(hybrid: bool) -> void:
	var s := Fixture.new()
	s.setup(307, [], 128, "hospital")
	var p := s.player()
	p.x = s.blocks[SITE].x
	p.y = s.blocks[SITE].y
	p.inside = true
	s.set_barricade_strength(s.blocks[SITE], 21)
	for z in s.actors.slice(1):
		z.next_think = 481.0
		z.memory = SITE
		z.memory_until = 600
	s.begin(hybrid)
	_check(s.materialize_encounter(SITE).size() == 128 and s.npc_in_detail(s.actors[1]), "Active horde")
	var started := Time.get_ticks_usec()
	s.advance(6)
	var elapsed := Time.get_ticks_usec() - started
	_check(s.commands.get("attack", 0) > 0, "Horde breaches and reaches the player")
	_check(s.commands.get("break", 0) > 0 and s.turns >= 128, "Detailed siege resolves real attacks")
	print("Active horde hybrid=", hybrid, " us=", elapsed, " turns=", s.turns, " actions=", s.trace.size())
	_audit(s, 128)


func _hidden(hybrid: bool) -> void:
	var traces := []
	for occupied in [false, true]:
		var s := Observer.new()
		s.setup(41, ["NecroTech Lab Assistant"], 1, "office")
		var marker := s.block_at(15, 15)
		s.set_graffiti(marker, "Revive point", true)
		marker.known = false
		var worker: Dictionary = s.actors[1]
		worker.human_skills.append("lab_experience")
		worker.npc_known_markers = [marker.id]
		worker.inside = false
		s.give_item(worker, "syringe")
		var z: Dictionary = s.actors[2]
		z.wants_revive = true
		z.prefers_undead = false
		z.x = 15 if occupied else 14
		z.y = 15
		z.busy_until = 1500
		s.begin(hybrid, Vector3i.ZERO)
		s.advance(120)
		_check(not s.choice.is_empty() and s.metrics.revivals == 0 and not marker.known,
			"Worker acts without revealing a remote marker")
		traces.append(s.choice)
		_audit(s, 2)
	_check(traces[0] == traces[1], "Hidden patient cannot alter the worker's first choice")


func _transitions() -> void:
	var s := Fixture.new()
	s.setup(113, ["NecroTech Lab Assistant"], 1, "necrotech_lab")
	var worker: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	worker.human_skills.append_array(["lab_experience", "necronet"])
	s.give_item(worker, "syringe")
	z.inside = true
	z.busy_until = 1500
	s.begin(true, Vector3i.ZERO)
	_check(s._try(worker, "extract", 2) and worker.xp == 4, "Initial DNA reward")
	worker.next_think = 1500
	s._reset_npc_runtime()
	for i in 24:
		var radii := Vector3i.ZERO if i % 2 == 0 else Fixture.RADII
		s.configure_simulation_levels(Levels.Mode.HYBRID, radii)
		var level := s.simulation_levels.level_at(SITE)
		s.retain_simulation_detail(SITE, 10)
		_check(s.materialize_encounter(SITE) == [1, 2] and s.materialize_encounter(SITE) == [1, 2],
			"Repeated promotion resolves the same actors")
		s.advance_steps(10)
		_check(s.simulation_levels.level_at(SITE) == level and not s._try(worker, "extract", 2)
			and worker.xp == 4 and is_same(worker, s.actors[1]), "Demotion cannot reset a DNA reward")
		_audit(s, 2)
	z.zombie_skills.append("brain_rot")
	_check(not s._try(worker, "revive", 2) and not s.item_kind(worker, "syringe").is_empty(),
		"Brain Rot blocks an unpowered injection")
	var lab: Dictionary = s.blocks[SITE]
	lab.generator = true
	lab.fuel_until = 1500
	var ap: int = worker.ap
	_check(s._try(worker, "revive", 2) and worker.ap == ap - 10 and worker.xp == 14
		and z.human and z.down and s.item_kind(worker, "syringe").is_empty(), "One powered injection")
	s.configure_simulation_levels(Levels.Mode.LEGACY)
	s.advance(3)
	_check(not s._try(worker, "revive", 2) and s.metrics.revivals == 1 and worker.xp == 14, "No replay on fallback")
	_audit(s, 2)


func _migrations(hybrid: bool) -> void:
	var mode := Levels.Mode.HYBRID if hybrid else Levels.Mode.LEGACY
	for path in ["res://test-loot-trust-save.json", "res://test-survival-save.json"]:
		var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for version in [1, 2, 3]:
			var source: String = path
			if version < 3:
				# Exercise older schemas using real v3 characters, never overwrite the source.
				var old := original.duplicate(true)
				old.version = version
				for key in ["width", "height", "world_mode", "world_title", "world_config", "geography_source"]:
					old.erase(key)
				if version == 1:
					for key in ["clock_step", "clock_fraction", "event_sequence"]: old.erase(key)
					old.messages = old.messages.map(func(e): return e.text)
					for a in old.actors:
						a.erase("next_think")
						a.erase("last_action")
				source = "user://old.json"
				var file := FileAccess.open(source, FileAccess.WRITE)
				file.store_string(JSON.stringify(old))
				file.close()
			var s := Sim.new()
			s.configure_simulation_levels(mode)
			if not _check(original.version == 3 and s.load_from(source).is_empty(), "Load v%d %s" % [version, path]): continue
			_check(s.population_errors().is_empty() and s.actors.size() == original.actors.size()
				and s.rng.state == int(original.rng), "Migrated roster and RNG")
			_check(s.width == 10 and s.height == 10 and s.world_mode == "sandbox"
				and s.messages.size() == original.messages.size() and s.messages.back().text == original.messages.back().text,
				"Recover geography and message history")
			var renamed := 0
			for a in s.actors:
				var before: Dictionary = original.actors[a.id]
				# The established pre-sex upgrade can replace placeholder and incompatible names.
				if a.first != before.first or a.last != before.last:
					renamed += 1
					_check(a.id > 0 and not before.has("sex"), "Only pre-sex NPCs may be renamed")
				_check(a.job == before.job and a.id == before.id and a.x == before.x and a.y == before.y
					and a.human == before.human and a.down == before.down and a.hp == before.hp
					and a.human_skills == before.human_skills and a.zombie_skills == before.zombie_skills
					and JSON.parse_string(JSON.stringify(a.inventory)) == before.inventory
					and a.xp == before.xp and a.ap == before.ap, "Retain actor %d" % a.id)
			print(path, " schema=", version, " hybrid=", hybrid, " renamed=", renamed)
			var copy := Sim.new()
			copy.configure_simulation_levels(mode)
			if not _check(s.save_to(SAVE) == OK and copy.load_from(SAVE).is_empty(), "Upgrade to current save"): continue
			s.advance(90)
			copy.advance(30)
			copy.advance(60)
			_check(s.population_errors().is_empty() and copy.population_errors().is_empty()
				and s.metrics == copy.metrics and s.rng.state == copy.rng.state and s.actors == copy.actors
				and s.blocks == copy.blocks and s.world_events.data() == copy.world_events.data(),
				"Replay after v%d migration %s hybrid=%s" % [version, path, hybrid])
