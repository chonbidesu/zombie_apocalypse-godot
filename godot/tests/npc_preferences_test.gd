extends "res://tests/npc_cooperation_test.gd"
## Real decisions and transactions with the same local view at each level.
const Pref = preload("res://scripts/npc_utility/preferences.gd")
const Field = preload("res://scripts/npc_utility/field_work.gd")
const Combat = preload("res://scripts/npc_utility/combat_expedition.gd")
const Supplies = preload("res://scripts/npc_utility/supplies.gd")
const TECH := "NecroTech Lab Assistant"


func _initialize() -> void:
	_profiles()
	_choices()
	_power()
	_entry_pair()
	_spare()
	_marker()
	for mode in ["legacy", "active", "neighbourhood", "strategic"]:
		_sorties(mode)
		_patients(mode, 1)
		_patients(mode, 2)
	print("B10 preferences %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))


func _profiles() -> void:
	var s := _fixture(["Consumer", "Consumer"], 0)
	_start(s, "strategic")
	var a: Dictionary = s.actors[1]
	var state: int = s.rng.state
	var original := Pref.profile(s, a)
	var profiles := {}
	var masks := {}
	for axis in Pref.Trait.values(): masks[axis] = 0
	var other := a.duplicate()
	for id in range(1, 257):
		other.id = id
		var word := Pref.profile(s, other)
		profiles[word] = true
		for axis in masks:
			var value := Pref.level(s, other, axis)
			masks[axis] |= 1 << value
	_check(profiles.size() >= 250 and s.rng.state == state, "Same occupation yields diverse profiles without RNG draws")
	for axis in masks:
		_check(masks[axis] == 15, Pref.Trait.keys()[axis] + " has exactly four bounded values")
	other = a.duplicate()
	other.job = "Doctor"
	_check(Pref.profile(s, other) != original, "Occupation contributes to the profile")
	s.world_seed += 1
	_check(Pref.profile(s, a) != original, "World seed contributes to the profile")
	s.world_seed -= 1
	other = a.duplicate()
	other.human = false
	other.xp = 320
	other.home += 1
	other.hp = 4
	_check(Pref.profile(s, other) == original, "Life state, skills, location and health do not reroll identity")
	s.retain_simulation_detail(a.home, 60)
	_check(Pref.profile(s, a) == original and s.save_to(SAVE) == OK, "Promotion retains profile")
	var copy := Fixture.new()
	copy.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	_check(copy.load_from(SAVE).is_empty() and Pref.profile(copy, copy.actors[1]) == original, "Reload derives the same profile")
	_check(s.rng.state == state, "No gameplay randomness spent")


func _choices() -> void:
	var s := _fixture(["Medic"], 0)
	var a: Dictionary = s.actors[1]
	var home := _building(s, 8, "office", 6)
	_start(s, "legacy")
	var options := {"rest":{}, "reserve":{}, "service":{}, "migrate":{}, "stock":{}}
	a.ap = 11
	for seed_value in range(1, 129):
		s.world_seed = seed_value
		options.rest[Team.ready_to_rest(s, a, home)] = true
		options.reserve[Pref.reserve(s, a, Field.RESERVE)] = true
		options.service[Pref.service_margin(s, a, Field.RESERVE)] = true
		options.migrate[Pref.migrate_ap(s, a, home)] = true
		options.stock[Supplies.syringe_target(s, a)] = true
	_check(options.rest.size() == 2 and options.reserve.keys().min() == 8 and options.reserve.keys().max() == 10, "Separate safe session and outing limits")
	_check(options.service.size() > 2 and options.migrate.size() > 2 and options.stock.size() == 4, "Service, relocation and stock targets vary")
	a.infected = true
	_check(not Team.ready_to_rest(s, a, home), "Infection overrides voluntary rest")
	a.infected = false
	for seed_value in [23, 42]:
		for hp in [41, 50]:
			var t := _fixture(["Medic"], 1)
			t.world_seed = seed_value
			var m: Dictionary = t.actors[1]
			m.hp = hp
			m.human_skills.append_array(["firearms", "pistol_training", "advanced_pistol"])
			t.give_item(m, "first_aid_kit")
			t.actors[2].x += 1
			t.actors[2].wants_revive = false
			_start(t, "legacy")
			Combat.quiet(t, m, t.current_block(m))
			_check(Combat.active(m) == (hp == 50 or seed_value == 42), "Risk tolerance gates elective exposure")
			if hp == 50 and Combat.active(m):
				_check(m.ap_session.secondary == ("whack" if seed_value == 23 else "attack"), "Same spare kit, different XP choice")


func _sorties(mode: String) -> void:
	var counts := {}
	for seed_value in [23, 25, 41, 42, 43, 44, 45]:
		var s := _fixture(["Firefighter"], 1)
		s.world_seed = seed_value
		var a: Dictionary = s.actors[1]
		s.actors[2].busy_until = 9000
		s.actors[2].wants_revive = false
		_start(s, mode)
		for minute in 180:
			s.advance(1)
			if s.commands.has("enter"): break
		var strikes: int = s.commands.get("attack", 0)
		_check(strikes == Pref.strikes(s, a) and a.inside and s.spent == strikes + 2, mode + " personal strike limit and both legs paid")
		counts[strikes] = true
		_audit(s, mode)
	_check(counts.size() >= 2 and counts.has(9), mode + " similar fighters vary up to the original cap " + str(counts))


func _patients(mode: String, count: int) -> void:
	var s := _fixture([TECH, TECH], count)
	var marker := _building(s, 9, "church")
	s.set_graffiti(marker, "Revive point", true)
	for a in s.actors.slice(1, 3):
		a.human_skills.append("lab_experience")
		s.give_item(a, "syringe")
		a.prefers_undead = false
	for z in s.actors.slice(3):
		z.x = marker.x
		z.wants_revive = true
		z.human_skills = ["construction"]
		z.busy_until = 9000
	_start(s, mode)
	var home: Dictionary = s.blocks[Fixture.SITE]
	var lead: Dictionary = s.actors[1]
	_check(s.npc_planner.service_target(s, lead, 2).is_empty() == (count == 1), "Only a visible queue merits a pair")
	s.advance(120 if mode == "strategic" else (15 if mode == "neighbourhood" else 1))
	_check(s.commands.get("leave", 0) == count, mode + " one street departure per patient " + str(s.trace))
	var targets := {}
	for trip in home.get("service_trips", []): targets[trip.patient] = true
	_check(targets.size() == count, mode + " distinct announced patients")
	s.advance(14)
	_check(s.metrics.revivals == count and s.commands.get("extract", 0) == count, mode + " real DNA and injections " + str(s.trace))
	_audit(s, mode)


func _power() -> void:
	var s := _fixture(["Firefighter", "Firefighter"], 0)
	var home := _building(s, 8, "office")
	var factory := _building(s, 9, "factory")
	_start(s, "legacy")
	var a: Dictionary = s.actors[1]
	var b: Dictionary = s.actors[2]
	_check(s.wanted_supply(b) == "portable_generator", "Unstaffed shelter needs power")
	a.supply_kind = "portable_generator"
	a.supply_goal = factory.id
	_check(s.npc_planner.supplies.run_trip(s, a, home) and s.wanted_supply(b) == "fuel_can", "Runner frees colleague for complementary fuel")
	b.inside = false
	_check(s.wanted_supply(b) == "portable_generator", "No access to interior notices from outside")
	b.inside = true
	s.behaviour_policy = Fixture.BehaviourPolicy.ORIGINAL
	_check(s.wanted_supply(b) == "portable_generator", "Reference ignores notices")
	s.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	home.last_generator_trip = s.minute - 45
	_check(s.wanted_supply(b) == "portable_generator", "Missing runner can be replaced")


func _entry_pair() -> void:
	var s := _fixture(["Volunteer", "Volunteer"], 0)
	var home := _building(s, 8, "hospital", 10)
	var link := _building(s, 7, "office", 6)
	home.npc_entry = link.id
	link.npc_ingress = true
	for a in s.actors.slice(1): a.human_skills.append("free_running")
	_start(s, "strategic")
	_check(Shelter.maintain_entry(s, s.actors[1], home), "First builder takes the roof link")
	_check(not Shelter.maintain_entry(s, s.actors[2], home) and s.commands == {"move":1}, "One builder remains home")
	home.last_entry_trip = s.minute - 15
	_check(Shelter.maintain_entry(s, s.actors[2], home), "Visible unfinished entry can get relief")


func _spare() -> void:
	for seed_value in [23, 41]:
		var s := _fixture(["Firefighter", "Medic"], 0)
		s.world_seed = seed_value
		var a: Dictionary = s.actors[1]
		var b: Dictionary = s.actors[2]
		for i in 2: s.give_item(a, "first_aid_kit")
		var uid: int = s.item_kind(a, "first_aid_kit").uid
		_start(s, "legacy")
		var gift := Team.share(s, a, [a, b])
		_check(gift == (seed_value == 41), "Altruism changes optional second kit")
		if gift:
			_check(s.spent == 1 and Team.Aid.kits(a) == 2 and not s.item_by_uid(b, uid).is_empty(), "Paid transfer of the actual UID")
			_check(not Team.share(s, b, [b, a]), "No return gift loop")


func _marker() -> void:
	var s := _fixture([TECH, TECH], 0)
	var marker := _building(s, 11, "church")
	s.set_graffiti(marker, "Revive point", true)
	for a in s.actors.slice(1):
		a.npc_known_markers = [marker.id]
		a.human_skills.append("lab_experience")
		s.give_item(a, "syringe")
	_start(s, "legacy")
	var home: Dictionary = s.blocks[Fixture.SITE]
	_check(s.Revival.depart(s, s.actors[1], home) and not s.Revival.depart(s, s.actors[2], home), "One exploratory trip per marker")
	var copy := Fixture.new()
	copy.behaviour_policy = Fixture.BehaviourPolicy.REVISED
	_check(s.save_to(SAVE) == OK and copy.load_from(SAVE).is_empty(), "Reload with dispatch notice")
	var room: Dictionary = copy.blocks[home.id]
	_check(not copy.Revival.depart(copy, copy.actors[2], room), "Notice prevents duplicate after reload")
	room.service_trips[0].at -= 30
	_check(copy.Revival.depart(copy, copy.actors[2], room), "Expired lead can be investigated")
	home.service_trips[0].patient = s.actors.size()
	_check(s.save_to(SAVE) == OK and not copy.load_from(SAVE).is_empty(), "Reject invalid patient before replacing city")
