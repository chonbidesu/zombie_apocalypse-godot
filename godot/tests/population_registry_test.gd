extends SceneTree

const Sim = preload("res://scripts/simulation.gd")
const Registry = preload("res://scripts/population_registry.gd")
const Flags = preload("res://scripts/npc_significance.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const SAVE := "user://population-registry-test.json"
var checks := 0
var failures := 0


func _initialize() -> void:
	_lifecycle()
	_interactions()
	_worlds()
	_migration()
	_corruption()
	print("Population registry: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok


func _audit(s: Sim, expected: int) -> void:
	var errors := s.population_errors()
	_check(errors.is_empty(), "Population integrity " + str(errors))
	var c := s.population_registry.counts()
	var whole := s.population()
	var humans := 0
	var zombies := 0
	var down := 0
	for a: Dictionary in s.actors:
		if a.down: down += 1
		elif a.human: humans += 1
		else: zombies += 1
	_check(c.total == expected and c.total == c.survivors_inside + c.survivors_outside
		+ c.zombies_inside + c.zombies_outside + c.downed + c.dormant + c.revivifying
		and humans == whole.humans and zombies == whole.zombies and down == whole.down
		and humans + zombies + down == expected + 1, "Exclusive membership conserves the original roster")


func _place(a: Dictionary, b: Dictionary, inside: bool) -> void:
	a.x = b.x
	a.y = b.y
	a.inside = inside


func _action(s: Sim, a: Dictionary, command: String, target := -1, data := {}) -> void:
	a.busy_until = s.now()
	var error := s.reason(a, command, target, data)
	if not _check(error.is_empty(), command + " rejected " + error): return
	s.execute(a, command, target, data)
	_audit(s, s.actors.size() - 1)


func _lifecycle() -> void:
	var s := Sim.new()
	s.start(4815, "Doctor")
	var r := s.population_registry
	var p := s.player()
	var patient: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[15]
	var body: Dictionary = s.actors[18]
	var b: Dictionary = s.blocks[44]
	b.barricade = 0
	b.doors = false
	for a in s.actors: _place(a, s.blocks[0], false)
	for a in [p, patient, z, body]: _place(a, b, true)
	s.reindex()
	_audit(s, 32)
	_check(r.membership(0).is_empty() and r.counts(44) == {"total":3, "survivors_inside":1,
		"survivors_outside":0, "zombies_inside":1, "zombies_outside":0, "dormant":1,
		"downed":0, "revivifying":0, "seeking":0}, "Block census excludes the player")
	_action(s, patient, "leave")
	_check(r.counts(44).survivors_outside == 1, "Leave changes the compartment")
	_action(s, patient, "move", -1, {"dx":1, "dy":0})
	_check(r.counts(44).survivors_outside == 0 and r.ids_at(45, Registry.State.SURVIVOR_OUTSIDE) == [1],
		"Relocation changes both sites")
	_action(s, patient, "move", -1, {"dx":-1, "dy":0})
	_action(s, patient, "enter")
	_action(s, p, "dump", body.id)
	_check(not r.membership(body.id).inside and r.counts(44).dormant == 1, "Dump keeps the same dormant body")
	z.zombie_skills.append("feeding_drag")
	patient.hp = 10
	_action(s, z, "drag", patient.id)
	_check(r.counts(44).zombies_outside == 1 and r.counts(44).survivors_outside == 1, "Drag moves both actors")
	var belongings := JSON.stringify(patient.inventory)
	s.die(patient, 5)
	_check(r.counts(44).downed == 1 and r.counts(44).seeking == 0, "A downed former survivor is not standing")
	s.minute = patient.ready_at
	s.clock_step = s.minute * 10
	_action(s, patient, "stand")
	_check(r.counts(44).seeking == 1 and r.counts(44).zombies_outside == 2, "Seeking is a subset of zombies")
	_action(s, p, "leave")
	p.human_skills.append("lab_experience")
	s.give_item(p, "syringe")
	_action(s, p, "revive", patient.id)
	_check(r.counts(44).revivifying == 1 and r.counts(44).seeking == 0, "Treatment changes membership immediately")
	_round_trip(s)
	s.minute = patient.ready_at
	s.clock_step = s.minute * 10
	_action(s, patient, "stand")
	_check(r.counts(44).survivors_outside == 1 and patient.hp == s.max_hp(patient) / 2
		and is_same(patient, s.actors[1]) and JSON.stringify(patient.inventory) == belongings,
		"Death and treatment retain the original actor and inventory")
	var dormant: int = r.counts().dormant
	s.reanimate_bodies()
	_audit(s, 32)
	_check(r.counts().dormant < dormant and r.counts().downed == dormant - r.counts().dormant,
		"Stirring bodies must still stand")
	patient.infected = true
	patient.hp = 1
	_action(s, patient, "wait")
	_check(patient.down and r.membership(1).state == Registry.State.DOWNED, "Infection uses the same death hook")


func _interactions() -> void:
	var s := Sim.new()
	s.start(23)
	var p := s.player()
	var friend: Dictionary = s.actors[1]
	var witness: Dictionary = s.actors[2]
	var z: Dictionary = s.actors[15]
	for a in [p, friend, witness, z]: _place(a, s.blocks[44], true)
	s.reindex()
	_check(friend.significance == 0 and z.significance == 0, "Co-location alone does not mark NPCs")
	s.give_item(p, "radio")
	var radio: Dictionary = p.inventory.back()
	radio.frequency = 28.25
	_action(s, p, "give", friend.id, {"uid":radio.uid})
	_check(friend.significance & Flags.PLAYER and friend.significance & Flags.TRANSFER
		and is_same(friend.inventory.back(), radio), "Gift transfers the exact item and marks the recipient")
	s.add_trust(friend, p, 10)
	_action(s, p, "attack", friend.id, {"unarmed":true})
	_check(not friend.trust.has("0") and friend.significance & Flags.TRUST and friend.significance & Flags.COMBAT
		and witness.significance & Flags.PLAYER and witness.significance & Flags.COMBAT, "Hostility preserves prior trust history")
	_action(s, z, "attack", p.id)
	_check(z.significance & Flags.PLAYER and z.significance & Flags.COMBAT, "Incoming attacks mark the attacker even on a miss")
	var helper: Dictionary = s.actors[3]
	var other: Dictionary = s.actors[4]
	s.add_trust(helper, other, 10)
	_check(helper.significance == Flags.TRUST and other.significance == Flags.TRUST, "NPC relationships mark both parties")
	s.give_item(helper, "first_aid_kit")
	s.give_item(helper, "first_aid_kit")
	s.add_trust(helper, p, 100)
	for attempt in 10:
		s.request_supplies(p, helper)
		if helper.significance & Flags.TRANSFER: break
		s.minute += 10
	_check(helper.significance & Flags.TRANSFER and helper.significance & Flags.PLAYER, "Successful sharing records the donor")
	s.die(friend)
	s.messages.clear()
	s.reindex()
	_round_trip(s)


func _round_trip(s: Sim) -> void:
	if not _check(s.save_to(SAVE) == OK, "Save succeeds"): return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	_check(data.version == Sim.SAVE_VERSION and not data.has("population_registry") and not data.has("spatial"),
		"Save excludes derived population and spatial indexes")
	var loaded := Sim.new()
	loaded.configure_simulation_levels(Levels.Mode.HYBRID)
	if not _check(loaded.load_from(SAVE).is_empty(), "Load succeeds"): return
	_audit(loaded, s.actors.size() - 1)
	_check(loaded.population_registry.counts() == s.population_registry.counts()
		and loaded.next_item_id == s.next_item_id and loaded.rng.state == s.rng.state, "Loading rebuilds without spawning or drawing RNG")
	for id in s.actors.size():
		var original: Dictionary = s.actors[id]
		var restored: Dictionary = loaded.actors[id]
		for key in ["id", "first", "last", "adjective", "job", "original_human", "inventory", "equipped",
				"human_skills", "zombie_skills", "ap", "xp", "trust", "request_after", "significance", "ready_at"]:
			if not _check(restored.get(key) == original.get(key), "Actor %d preserves %s" % [id, key]): return
		_check(loaded.population_registry.membership(id) == s.population_registry.membership(id), "Exact restored membership")


func _worlds() -> void:
	var s := Sim.new()
	s.configure_simulation_levels(Levels.Mode.HYBRID)
	if not _check(s.start(4815, "Private", {"mode":"malton", "survivors":2, "zombies":2}).is_empty(), "Malton starts"): return
	var carrier: Dictionary = s.actors[1]
	var body: Dictionary = s.actors[4]
	var gate := s.fort_gatehouse("Fort Perryn")
	for a in [carrier, body]: _place(a, s.block_at(84, 89), false)
	s.reindex()
	_action(s, carrier, "dump", body.id)
	var r := s.population_registry
	_check(r.ids_at(gate.id, Registry.State.SURVIVOR_INSIDE).has(1)
		and r.ids_at(gate.id, Registry.State.DORMANT).has(4) and not r.membership(4).inside,
		"Both NPCs relocate through the gatehouse")
	var config := {"mode":"random", "width":35, "height":22, "counts":{"hospital":12},
		"malls":0, "forts":0, "zoos":0, "survivors":24, "zombies":36}
	if not _check(s.start(23, "Private", config).is_empty(), "Rectangular world replaces Malton"): return
	_audit(s, 60)
	var far: Dictionary = s.actors[1]
	_place(far, s.blocks[769], false)
	_place(s.actors[2], s.blocks[1], false)
	_place(s.player(), s.blocks[0], false)
	s.reindex()
	_check(r.counts(gate.id).total == 0 and s.simulation_levels.level_at(769) == Levels.Level.STRATEGIC
		and r.membership(1).owner == Registry.Owner.INDIVIDUAL and r.membership(1).group_id == Registry.NO_GROUP,
		"Changing worlds clears old sites and preserves individual ownership everywhere")
	var identities := []
	for a: Dictionary in s.actors: identities.append([a.id, a.first, a.last, a.adjective, a.job, a.original_human])
	for hour in 24:
		s.advance(60)
		_audit(s, 60)
	_check(s.metrics.npc_actions > s.strategic.actions and s.strategic.actions > 0
		and far.last_action != "" and not far.dormant and is_same(far, s.actors[1]),
		"Local and distant actors work without replacing the original survivor")
	for a: Dictionary in s.actors:
		_check(identities[a.id] == [a.id, a.first, a.last, a.adjective, a.job, a.original_human], "Roster survives midnight")
	_round_trip(s)
	config.survivors = 0
	config.zombies = 0
	_check(s.start(23, "Private", config).is_empty(), "Empty city starts")
	_audit(s, 0)


func _write(data: Dictionary) -> void:
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "", true, true))
	file.close()


func _migration() -> void:
	var s := Sim.new()
	s.start(4815)
	s.add_trust(s.actors[1], s.player(), 20)
	s.actors[2].request_after["3"] = 700
	s.actors[4].hostile_to_player_until = 100
	s.claim_grasp(s.actors[15], s.actors[5])
	s.actors[6].last_action = "give"
	s.actors[16].last_action = "attack"
	s.save_to(SAVE)
	var original: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	for version in [1, 2, 3]:
		var old := original.duplicate(true)
		old.version = version
		old.erase("roster_size")
		for a: Dictionary in old.actors: a.erase("significance")
		if version == 1:
			old.messages = ["Earlier message"]
			for key in ["clock_step", "clock_fraction", "event_sequence"]: old.erase(key)
			for a: Dictionary in old.actors:
				a.erase("last_action")
				a.erase("next_think")
		else:
			old.messages[0].dna_report = {"target":17}
			old.messages[0].actor = 0
		_write(old)
		var loaded := Sim.new()
		if not _check(loaded.load_from(SAVE).is_empty(), "Load v%d" % version): return
		_audit(loaded, 32)
		var roster := loaded.actors
		_check(roster[1].significance == (Flags.PLAYER | Flags.TRUST)
			and roster[2].significance == Flags.RELATIONSHIP and roster[3].significance == Flags.RELATIONSHIP
			and roster[4].significance == (Flags.PLAYER | Flags.COMBAT)
			and roster[5].significance & Flags.COMBAT and roster[15].significance & Flags.COMBAT,
			"Migration preserves both ends of identifiable relationships")
		if version >= 2:
			_check(roster[6].significance == Flags.TRANSFER and roster[16].significance == Flags.COMBAT
				and roster[17].significance == Flags.PLAYER, "Migrate structured action evidence")
		_check(roster[18].significance == 0 and roster[18].first == s.actors[18].first
			and roster[1].inventory == s.actors[1].inventory and loaded.rng.state == s.rng.state,
			"Migration retains unmarked NPCs, inventory and RNG")
		_round_trip(loaded)
	for fault in ["duplicate", "missing", "bounds", "fraction", "flags"]:
		var bad := original.duplicate(true)
		match fault:
			"duplicate": bad.actors[2] = bad.actors[1].duplicate(true)
			"missing": bad.actors.pop_back()
			"bounds": bad.actors[1].x = s.width
			"fraction": bad.actors[1].y = 1.5
			"flags": bad.actors[1].significance = 32
		_write(bad)
		var player := s.player()
		_check(not s.load_from(SAVE).is_empty() and is_same(player, s.player()), "Reject %s before world replacement" % fault)
		_audit(s, 32)


func _corruption() -> void:
	var s := Sim.new()
	s.start(4815)
	var r := s.population_registry
	var a: Dictionary = s.actors[1]
	var m := r.membership(1)
	var copy := r.ids_at(m.site, m.state)
	copy.clear()
	_audit(s, 32)
	r._blocks[m.site][m.state].append(1)
	_check(not s.population_errors().is_empty(), "Detect duplicate ownership")
	s.reindex()
	r._blocks[m.site][m.state].erase(1)
	_check(s.population_errors().has("Incorrect population total"), "Detect missing membership and bad totals")
	s.reindex()
	r._members[1].group_id = 7
	_check(not s.population_errors().is_empty(), "Detect competing travelling ownership")
	s.reindex()
	s.spatial[m.site].erase(1)
	_check(not s.population_errors().is_empty(), "Detect stale targeting index")
	s.reindex()
	a.inside = not a.inside
	_check(not s.population_errors().is_empty(), "Detect stale compartment")
	a.x = s.width
	_check(s.population_errors().has("Invalid location for actor 1"), "Reject coordinates aliasing another row")
	a.x = 0
	s.reindex()
	s.actors[1] = s.actors[2]
	_check(not s.population_errors().is_empty(), "Detect duplicate identity")
	s.actors[1] = a
	s.actors.pop_back()
	_check(not s.population_errors().is_empty(), "Detect lost roster tail")
	s.reindex()
	_check(not s.population_errors().is_empty() and s.save_to(SAVE) == ERR_INVALID_DATA,
		"Rebuilding cannot legitimize a truncated roster or overwrite a save with it")
