extends RefCounted

const Fixture = preload("res://tests/pds/fixture.gd")
const Config = preload("res://scripts/pds/config.gd")
const Audit = preload("res://tests/pds/audit.gd")
const Metrics = preload("res://scripts/pds/metrics.gd")
const Worker = preload("res://scripts/sleep_simulation.gd")
const C = preload("res://scripts/catalog.gd")
const World = preload("res://scripts/world_builder.gd")
const Memory = preload("res://scripts/npc_utility/location_memory.gd")
const AI = preload("res://scripts/npc_ai.gd")
const ROOM := {"mode": "random", "width": 10, "height": 10, "counts": {"hospital": 100},
	"forts": 0, "zoos": 0, "malls": 0, "survivors": 3, "zombies": 3}

var checks: Array = []
var failures: Array = []
var traces := {}
var checkpoints := {}
var census := {}
var matrix := {}
var totals: Metrics
var s: Fixture
var p: Dictionary
var b: Dictionary
var label: String
var output: String
var counters: bool
var alternate_dispatches := 0


func check(ok: bool, message: String) -> void:
	checks.append([label, message, ok])
	if not ok: failures.append([label, message])


func _finish() -> void:
	if s == null: return
	check(s.integrity().is_empty(), "registry, ordered occupancy, resources and unique items")
	check(s.isolated() and s.violations.is_empty(), "isolation " + str(s.violations))
	check(s.observer.complete(), "balanced observer scopes")
	alternate_dispatches += s.alternate_dispatches
	totals.merge(s.observer)
	traces[label] = {"events": s.events, "draws": s.rng.draws, "scans": s.scans, "touches": s.touched}
	checkpoints[label] = {"state": s.fingerprint(), "rng": str(s.rng.state), "calls": s.events.size(),
		"draws": s.rng.draws.size(), "step": s.clock_step, "inventory_changes": s.inventory_changes}


func _world(name: String, config: Dictionary, job: String = "Volunteer") -> void:
	_finish()
	label = name
	s = Fixture.new(counters)
	s.audit = true
	check(s.start(Config.SEED, job, config).is_empty(), "generation")
	p = s.player()
	b = s.current_block(p)


# Generated IDs and equipment persist. Controlled placement and skill/loadout
# changes are fixture inputs. Park unrelated turns while testing one rule.
func _room(name: String, job: String = "Volunteer") -> void:
	_world(name, ROOM, job)
	b = s.blocks[44]
	s.npc_schedule.clear()
	for a in s.actors:
		a.x = 4 if a.id == 0 else 0
		a.y = a.x
		a.inside = true
		if a.id > 0: a.next_think = 100000.0
	s.reindex()


func _place(id: int, inside: bool = true, standing: bool = true) -> Dictionary:
	var a: Dictionary = s.actors[id]
	a.x = b.x
	a.y = b.y
	a.inside = inside
	a.down = not standing
	a.dormant = false
	a.hp = 50 if standing else 0
	s.reindex()
	return a


func _advance(steps: int = 16) -> void:
	s.npc_schedule.clear()
	s.advance_steps(steps)


func run(enabled: bool, directory: String) -> void:
	counters = enabled
	output = directory
	totals = Metrics.new(enabled)
	_geography()
	_guards()
	_clock()
	_observations()
	_recovery()
	_doors()
	_combat()
	_medicine()
	_revival()
	_dna()
	_supply()
	_infrastructure()
	_skills()
	_persistence()
	_worker()
	_finish()
	check(alternate_dispatches == 0 and totals.complete(), "zero alternate dispatches and valid merge")
	check(totals.counts.is_empty() != enabled and totals.exclusive_usec.is_empty() != enabled,
		"observer switch takes effect")


func _geography() -> void:
	_world("malton", {"mode": "malton", "survivors": 2, "zombies": 13})
	matrix = Audit.catalog(s)
	check(matrix.errors.is_empty(), "complete action coverage " + str(matrix.errors))
	var map := Audit.geography(s)
	census.malton = map
	check(map.errors.is_empty() and map.blocks == 10000 and map.districts.size() == 100,
		"100 full suburbs, known types and two non-fort markers each")
	check(map.susceptible == 5201 and map.majority == 2678 and map.empty == 0, "strict local majorities")
	var counts := s.population_registry.counts()
	check(counts.total == 15 and counts.dormant == 11 and s.revive_sites.size() == 200, "generated population and markers")
	var marker: Dictionary = s.blocks[s.revive_site_ids()[0]]
	s.set_graffiti(marker, "", true)
	check(s.revive_sites.size() == 199 and not marker.revive_point, "erase marker")
	s.set_graffiti(marker, "  ReViVe PoInT  ", true)
	check(marker.revive_point and s.revive_sites.size() == 200, "normalize marker")
	check(World.population_defaults(100, 100, "easy") == Vector2i(720, 900)
		and World.population_defaults(100, 100, "medium") == Vector2i(1500, 1500)
		and World.population_defaults(100, 100, "hard") == Vector2i(540, 2400), "preset counts")
	_world("partial", {"mode": "random", "width": 23, "height": 17, "counts": {},
		"forts": 0, "malls": 0, "zoos": 0})
	census.partial = Audit.geography(s)
	check(s.actors.size() == 119 and s.revive_sites.is_empty() and census.partial.districts.size() == 6
		and census.partial.empty == 6 and census.partial.majority == 0, "scaled partial districts without shelters")
	_world("sandbox", {})
	census.sandbox = Audit.geography(s)
	check(s.actors.size() == 33 and s.population_registry.counts().dormant == 15
		and s.population().zombies == 3 and s.npc_schedule._due.size() == 17, "sandbox cohort and initial tickets")
	check(s.population_registry.membership(0).is_empty() and s.actors[1].id == 1, "player excluded from NPC ownership")


func _guards() -> void:
	_room("guards")
	var a: Dictionary = s.actors[1]
	var before := s.fingerprint()
	s.remote[a.id] = true
	s.route_actor = a.id
	s._npc_turn(a)
	s.npc_planner.turn(s, a)
	s.npc_planner.prepare(s, a)
	s.npc_planner._offer(s, a, 1.0, "wait")
	s.query_route(0, 44)
	s._schedule_npc(a, 4811)
	s.audit = false
	s.population()
	s.audit = true
	check(s.violations == ["remote turn 1", "remote planner 1", "remote prepare 1", "remote offer 1", "remote route 1",
		"remote schedule 1", "full pass population.blocks"] and s.fingerprint() == before
		and s.route_cache.requests == 0, "negative controls blocked before dispatch")
	s.record("blocked_controls", -1, s.violations.duplicate())
	s.violations.clear()
	s.remote.clear()
	s.route_actor = -1
	check(not s.start(1, "Volunteer", {"mode": "other"}).is_empty()
		and not s.start(1, "Volunteer", {"survivors": 2001}).is_empty()
		and not s.start(1, "Volunteer", {"policy": "other"}).is_empty(), "no clamps or alternate profiles")
	var bad := Metrics.new()
	bad.begin_scope("outer")
	bad.end_scope("wrong")
	check(not bad.complete(), "unbalanced scope detected")
	var native := RandomNumberGenerator.new()
	native.state = s.rng.state
	check(s.rng.randf() == native.randf() and s.rng.randi_range(1, 7) == native.randi_range(1, 7)
		and s.rng.randf_range(2.0, 40.0) == native.randf_range(2.0, 40.0)
		and s.rng.state == native.state, "delegate matches native draws")


func _clock() -> void:
	_room("clock")
	check(s.minute == 480 and s.clock_step == 4800 and s.time_speed() == 1, "clock origin")
	s.elapse(0.15)
	check(s.clock_step == 4801 and is_equal_approx(s.clock_fraction, 0.5), "fractional steps")
	s.elapse(0.05)
	check(s.clock_step == 4802 and is_zero_approx(s.clock_fraction), "fraction carried once")
	var h := _place(1)
	var z := _place(4, false)
	h.ap = 0
	z.ap = 0
	s._begin_npc_recovery(h)
	s._begin_npc_recovery(z)
	check(h.recovery_mode == "sleep" and s._npc_due(h) == 12300 and z.recovery_mode == "exhausted_rest"
		and s._npc_due(z) == 10800, "safe sleep to 50 and exposed exhaustion to 20")
	p.ap = 49
	s.advance_steps(297)
	check(p.ap == 49 and h.ap == 0 and z.ap == 0, "no early refill")
	s.advance_steps(1)
	check(p.ap == 50 and h.ap == 2 and z.ap == 1 and not s._try(h, "wait"), "global AP boundary, offline rejection")
	s.advance_steps(300)
	check(p.ap == 50, "cap")
	_room("tickets")
	h = _place(1)
	var second := _place(2)
	s._schedule_npc(second, 4820)
	s._schedule_npc(h, 4810)
	s._schedule_npc(h, 4820)
	check(s.npc_schedule.next_after(4800) == 4820 and s.npc_schedule.take(4820) == [1, 2], "replace and sort tickets")
	s.route_actor = 1
	check(s.query_route(44, 55).size() == 2 and s.query_route(44, 55).size() == 2
		and s.route_cache.hits == 1, "one diagonal hop, directed path cache")
	s.route_actor = -1
	var memory = s.npc_planner.memory
	memory.remember(1, Vector2i(4, 4), 480, PackedByteArray([255, 0, 0, 0, 0]))
	check(Memory.SITES_PER_ACTOR == 12 and memory.knows(1, 44) and Memory.confidence(720) == 0.5, "bounded local evidence")
	s.npc_cursor = 2
	s._schedule_npc(h, 4801)
	s._schedule_npc(second, 4801)
	s.advance_steps(1)
	var turns := s.events.filter(func(event): return event[1] == "turn")
	check(turns.size() == 2 and turns[0][4] == 2 and turns[1][4] == 1, "ordinary planner rotates equal deadlines")
	check(s._npc_due(h) - s.clock_step in range(20, 37) or s._npc_due(h) - s.clock_step in range(70, 131),
		"think time differs from cooldown")
	_room("reaction", "Corpse")
	h = _place(1, false)
	check(s.act("leave").ok and h.next_survivor_reaction_step == 4920 and h.busy_until == 483.2,
		"survivor reaction delay and interval")
	_advance(32)
	check(s._try(h, "move", -1, {"dx": 1, "dy": 0}) and h.busy_until == s.now() + 3.0, "visible travel delay")


func _observations() -> void:
	_room("utility")
	var tech := _place(1)
	tech.human_skills = ["necro_employment", "lab_experience"]
	tech.npc_necro_start = true
	s.give_item(tech, "dna_extractor")
	s.give_item(tech, "syringe")
	var z := _place(4)
	z.human_skills = ["construction"]
	var covered: Dictionary = s.npc_planner._human_context(s, tech, b, s.occupants(b, true))
	_place(0, false)
	var exposed: Dictionary = s.npc_planner._human_context(s, tech, b, s.occupants(b, true))
	s.record("danger", 1, [covered.danger, exposed.danger])
	check(covered.danger == 0.0 and exposed.danger > covered.danger and exposed.enemies == 1
		and s.npc_seen_occupants(tech, s.blocks[0]).is_empty(), "local danger threshold and bounded visibility")
	s._schedule_npc(tech, 4801)
	s.advance_steps(1)
	check(tech.last_action == "extract" and s.dna_human_training(z) and tech.xp == 4, "observed training before service")
	s.advance_steps(s._npc_due(tech) - s.clock_step)
	check(tech.last_action == "revive" and tech.ap == 48 and tech.xp == 14 and z.human and z.down,
		"ordinary scored offer pays for service")
	check(s.events.any(func(e): return e[1] == "offer" and e[5][0] == "revive"), "offer traced")
	_room("queries")
	s.give_item(p, "gps_unit")
	check(s.act("locate").ok and b.known and s.scans.get("gps.blocks") == 1, "GPS scans map")
	_advance()
	b.generator = true
	b.fuel_until = s.minute + 100
	s.give_item(p, "radio_transmitter")
	check(s.act("install_radio").ok and b.radio and b.radio_hp == 6, "install powered station")
	_advance()
	check(not s.act("broadcast", -1, {"frequency": 27.0}).ok and s.act("broadcast", -1, {"text": "defend"}).ok
		and s.radio_defense["2801"].until == s.minute + 90, "legal band and defense call deadline")
	_room("requests")
	var donor := _place(1)
	donor.trust["0"] = 100
	s.give_item(donor, "first_aid_kit")
	s.give_item(donor, "first_aid_kit")
	var uid: int = s._spare_item(donor, p).uid
	check(s.act("request", 1).ok and donor.request_after["0"] == s.minute + 10
		and donor.trust["0"] == 90 and not s.item_by_uid(p, uid).is_empty()
		and s.item_by_uid(donor, uid).is_empty(), "successful request preserves UID")
	_advance()
	var size: int = p.inventory.size()
	check(s.act("request", 1).ok and p.inventory.size() == size and p.ap == 48, "repeat request costs AP without a transfer")


func _recovery() -> void:
	_room("interrupt")
	p.ap = 35
	check(s.begin_rest(5).is_empty() and s.time_speed() == 8, "ordinary rest")
	var z := _place(4)
	check(s._try(z, "attack", 0) and not s.resting and not s.begin_rest(1).is_empty(), "danger interrupts and blocks rest")
	check(s.begin_sleep().is_empty() and s.time_speed() == 32 and not s.act("wait").ok, "sleep allows danger and blocks actions")
	s.accelerated_sleep = true
	check(s.time_speed() == 64, "optional sleep rate")
	var hits := 0
	for i in 45:
		if hits == 2: break
		_advance(10)
		var hp: int = p.hp
		if s._try(z, "attack", 0) and p.hp < hp: hits += 1
	check(hits == 2 and s.sleeping, "repeated injuries do not wake")
	z.inside = false
	s.reindex()
	s.set_barricade_strength(b, 1)
	for i in z.ap:
		if b.barricade == 0: break
		_advance(10)
		s._try(z, "break")
	check(b.barricade == 0 and s.sleeping, "breach does not wake")
	s.stop_rest()
	check(not s.resting and s.time_speed() == 1, "manual wake")
	_room("natural_wake")
	p.ap = 49
	s.begin_sleep()
	var remaining := s.elapse_sleep(100.0, 1000000, func(): return false)
	check(remaining == 0.0 and s.clock_step == 5100 and p.ap == 50 and not s.sleeping, "natural wake discards backlog")
	p.ap = 20
	s.begin_sleep()
	s.die(p)
	check(s.sleeping and p.down and not p.human, "death during sleep preserves sleep")
	s.stop_rest()
	check(s.time_speed() == 32 and not s.begin_sleep().is_empty(), "downed speed and sleep gate")


func _doors() -> void:
	_room("doors")
	s.set_barricade_strength(b, 10)
	check(s.act("leave").ok and p.ap == 49, "band four exit")
	_advance()
	s.set_barricade_strength(b, 11)
	check(not s.act("enter").ok and p.ap == 49, "band five blocks street entry")
	s.set_barricade_strength(b, 10)
	check(s.act("enter").ok and p.inside, "band four entry")
	_advance()
	s.set_barricade_strength(b, 11)
	check(not s.act("leave").ok and s.act("move", -1, {"dx": 1, "dy": 1}).ok
		and not p.inside and s.spatial[55] == [0], "ground exit still available")
	var z := _place(4, false)
	b.doors = true
	check(not s._try(z, "enter") and s.cost(z, "move") == 2, "zombie blocked and slow")
	z.zombie_skills.append("memories")
	check(not s._try(z, "enter"), "barricades trump Memories")
	s.set_barricade_strength(b, 0)
	z.zombie_skills.append("lurching_gait")
	check(s.cost(z, "move") == 1 and s._try(z, "enter") and z.ap == 48 and not b.doors, "open closed doors for two")
	_advance()
	check(s._try(z, "leave") and b.doors and z.ap == 47, "secure on exit")
	b.type = "church"
	check(not s.has_doors(b) and not s.doors_closed(b), "no closable doors")
	_room("roofs", "Scout")
	var dest: Dictionary = s.blocks[45]
	b.complex = "interior"
	dest.complex = b.complex
	dest.ruin = 3
	check(s.move_ends_inside(p, b, dest), "shared interior")
	dest.complex = ""
	check(s.free_run_connection(b, dest) and not s.can_free_run_between(p, b, dest), "ruin breaks roof route")
	p.hp = 4
	for i in 22:
		if p.hp == 1: break
		check(s.act("move", -1, {"dx": 1, "dy": 0}).ok and not p.inside, "ruined roof lands outside")
		_advance()
		if p.hp > 1:
			# Reset the start position for another independent crossing.
			_place(0)
			p.hp = 4
	check(p.hp == 1 and not p.down, "failed crossing injury floor")
	_room("fort", "Scout")
	dest = s.blocks[45]
	dest.fort = "A"
	dest.type = "armoury"
	check(not s.act("move", -1, {"dx": 1, "dy": 0, "free_run": false}).ok, "perimeter ingress forbidden")
	dest.type = "gatehouse"
	check(not s.act("move", -1, {"dx": 1, "dy": 0}).ok and
		s.act("move", -1, {"dx": 1, "dy": 0, "free_run": false}).ok and not p.inside, "gate approached outside")
	var inner: Dictionary = s.blocks[46]
	inner.type = "armoury"
	inner.fort = "A"
	_advance()
	check(not s.act("move", -1, {"dx": 1, "dy": 0}).ok and s.act("enter").ok, "gate must be entered")
	_advance()
	check(s.act("move", -1, {"dx": 1, "dy": 0}).ok and not p.inside, "no Free Running into armoury")
	_advance()
	check(s.act("move", -1, {"dx": 1, "dy": 1, "free_run": false}).ok, "one-way diagonal ground exit")


func _combat() -> void:
	_room("firearm", "Private")
	var z := _place(4)
	var gun := s.item_kind(p, "pistol")
	check(not s.act("attack", 2).ok and gun.ammo == 6 and p.ap == 50, "rejected shot preserves ammo and AP")
	var missed := false
	for i in 6:
		var hp: int = z.hp
		var xp: int = p.xp
		check(s.act("attack", 4).ok and gun.ammo == 5 - i and p.ap == 49 - i, "shot debited once")
		if hp == z.hp and xp == p.xp: missed = true
		check(not s.act("wait").ok and p.busy_until == s.now() + 0.7, "player cooldown")
		_advance()
	check(missed and not s.act("attack", 4).ok and s.act("reload").ok and gun.ammo == 6
		and s.item_kind(p, "pistol_clip").is_empty(), "paid miss, empty rejection and reload")
	s.give_item(z, "flak_jacket")
	check(s.attack_damage(z, s.attack_stats(p, z, "attack", gun)) == 4, "ranged armour")
	s.give_item(p, "flare_gun")
	b.type = "bank"
	z.fuel_soaked = true
	var flare := s.attack_stats(p, z, "attack", s.item_kind(p, "flare_gun"))
	check(flare.damage == 30 and flare.hit == 7.5, "fuel and fractional dark flare")
	_advance()
	check(s.act("attack", 4, {"uid": s.item_kind(p, "flare_gun").uid}).ok
		and s.item_kind(p, "flare_gun").is_empty(), "single-use shot")
	_room("headshot", "Private")
	z = _place(4)
	z.hp = 1
	p.human_skills.append_array(["pistol_training", "advanced_pistol", "headshot"])
	for i in 6:
		if z.down: break
		s.act("attack", 4)
		if not z.down: _advance()
	check(z.down and z.headshot == 5 and s.cost(z, "stand") == 15 and z.ready_at == s.minute + 30
		and p.xp == 11, "Headshot increases AP, preserves death deadline")
	_room("hostile", "Private")
	var victim := _place(1)
	var witness := _place(2)
	victim.hp = 2
	check(not s._try(witness, "attack", 1), "no generic survivor attack")
	for i in 6:
		if victim.down: break
		s.act("attack", 1)
		_advance()
	check(victim.down and victim.wants_revive and p.xp == 6 and s.hostile_survivor(witness)
		and witness.hostile_to_player_until >= 480 + 4320, "witness, actual half damage and five XP kill")
	check(s._try(witness, "attack", 0, {"unarmed": true}) and not s._try(witness, "wait"), "hostile retaliation and NPC cooldown")
	_room("undead", "Corpse")
	victim = _place(1)
	p.zombie_skills.clear()
	var stats := s.attack_stats(p, victim, "attack")
	check(stats.hit == 25 and stats.damage == 2 and not s.act("bite", 1).ok, "base claws and bite gate")
	p.zombie_skills = ["neck_lurch", "infectious_bite", "digestion", "scent_fear", "tangling_grasp"]
	p.hp = 40
	for i in 20:
		if victim.infected: break
		s.act("bite", 1)
		_advance()
	check(victim.infected and p.hp == 44 and p.xp == 4, "infection and digestion on bite")
	for i in 20:
		if p.grasp_target == 1: break
		s.act("attack", 1)
		_advance()
	check(p.grasp_target == 1 and victim.grasped_by == 0, "grasp")
	victim.hp = 1
	var old_xp: int = p.xp
	for i in p.ap:
		if victim.down: break
		s.act("attack", 1)
		_advance()
	check(victim.down and p.grasp_target == -1 and p.xp == old_xp + 21, "overkill capped, kill and scent bonus")


func _medicine() -> void:
	_room("medical")
	var z := _place(4)
	p.human_skills.append_array(["first_aid", "surgery"])
	b.generator = true
	b.fuel_until = s.minute + 1440
	for i in 30:
		if z.hp < 50: break
		s.act("attack", 4)
		_advance()
	var xp: int = p.xp
	var ap: int = p.ap
	check(xp > 0 and s.act("heal", 4).ok and z.hp == 50 and p.xp == xp + 5
		and p.ap == ap - 1 and s.item_kind(p, "first_aid_kit").is_empty(), "separately paid attack and capped zombie heal")
	var other := _place(1)
	other.hp = 10
	other.infected = true
	s.give_item(p, "first_aid_kit")
	_advance()
	check(s.act("heal", 1).ok and other.hp == 25 and not other.infected and p.xp == xp + 10, "powered Surgery")
	p.infected = true
	s.give_item(p, "first_aid_kit")
	_advance()
	check(s.act("heal", 0).ok and not p.infected and p.hp == 50 and p.xp == xp + 10, "self cure precedes infection charge")
	_room("feed", "Corpse")
	var corpse := _place(5, true, false)
	corpse.fed = 9
	p.hp = 40
	p.zombie_skills.append("digestion")
	check(s.act("feed", 5).ok and p.hp == 44 and p.xp == 0 and corpse.fed == 10, "feeding has no XP")
	_advance()
	check(not s.act("feed", 5).ok and p.ap == 49, "ten-feed cap")


func _revival() -> void:
	_room("player_conversion")
	var tech := _place(1)
	tech.human_skills = ["necro_employment", "lab_experience"]
	s.give_item(tech, "syringe")
	p.infected = true
	p.xp = 42
	var possessions: Array = p.inventory.duplicate(true)
	var step := s.clock_step
	check(p.human and s.begin_rest(1) != "", "living and initially full")
	s.die(p)
	check(not p.human and p.down and p.hp == 0 and p.ready_at == 510 and p.equipped == -1
		and p.inventory == possessions and p.xp == 42 and s.clock_step == step, "death removes player from human count immediately")
	p.ap = 40
	check(s.begin_rest(1).is_empty() and s._try(tech, "revive", 0) and not s.resting, "revival interrupts ordinary rest")
	check(p.human and p.down and p.hp == 0 and p.ready_at == 485 and s.clock_step == step
		and tech.xp == 10 and tech.ap == 49 and s.item_kind(tech, "syringe").is_empty()
		and s.trust_level(p, tech) >= 25, "injection immediately counts a downed human")
	check(s.population().down > 0 and p.infected and s.cost(p, "stand") == 10,
		"HUD down differs from human flag, infection retained")
	_advance(49)
	check(not s.act("stand").ok, "one step early")
	_advance(1)
	check(s.act("stand").ok and p.hp == 15 and p.ap == 30, "half health then stand infection debit")
	_advance()
	check(s.act("move", -1, {"dx": -1, "dy": 0}).ok and p.hp == 14, "infection charges for movement")
	_room("rot")
	var z := _place(4)
	z.zombie_skills.append_array(["brain_rot", "flesh_rot"])
	check(s.max_hp(z) == 60 and s.cost(p, "revive", 4) == 10 and not s.act("revive", 4).ok, "Rot gate outside lab")
	b.type = "necrotech_lab"
	b.generator = true
	b.fuel_until = s.minute + 1
	check(not s.act("revive", 4).ok, "NecroNet required")
	p.human_skills.append("necronet")
	z.inside = false
	s.reindex()
	check(not s.act("revive", 4).ok, "same compartment required")
	z.inside = true
	s.reindex()
	b.fuel_until = s.minute
	check(not s.act("revive", 4).ok, "expired lab")
	b.fuel_until += 1440
	p.ap = 1
	check(s.act("revive", 4).ok and z.human and z.down and z.prefers_undead and p.ap == -9,
		"Rot injection permits player debt and retains preference")
	_advance(50)
	check(s._try(z, "stand") and z.hp == 25, "Flesh Rot inactive in life")
	_advance()
	check(AI.return_to_undeath(s, z) and z.down and not z.human and not z.inside, "legal tall-building return")
	_room("forms")
	tech = _place(1)
	tech.human_skills = ["necro_employment", "lab_experience"]
	tech.home = 7
	var patient := _place(2)
	s.die(patient)
	s.give_item(tech, "syringe")
	check(s._try(tech, "revive", 2) and patient.home == 7 and not patient.wants_revive
		and patient.next_trip == s.minute + 90, "revived former human receives technician home")
	check(not s.act("revive", 2).ok, "no second injection while revivifying")
	z = _place(5, true, false)
	z.dormant = true
	s.reindex()
	check(not s._try(z, "stand") and s.act("revive", 5).ok and z.human and not z.dormant, "dormant target")
	var h := _place(3, false)
	var standing := _place(4, false)
	standing.wants_revive = true
	s.reindex()
	var bins := s.population_registry.counts()
	check(not h.inside and bins.seeking == 1 and bins.zombies_outside == 1 and bins.revivifying == 2
		and bins.dormant == 1 and bins.total == 6, "seeking subset and life states")
	_room("revived_headshot")
	z = _place(4)
	s.die(z, 5)
	check(s.act("revive", 4).ok and z.human and z.headshot == 5 and s.cost(z, "stand") == 15,
		"revival does not forgive a zombie Headshot")
	_room("midnight", "Corpse")
	s.clock_step = 14399
	s.minute = 1439
	var stirred := 0
	for i in 20:
		# Add no residents. Inspect the generated dormant cohort across midnights.
		_advance(1 if i == 0 else 14400)
		for id in [5, 6]:
			var a: Dictionary = s.actors[id]
			if a.dormant: continue
			check(a.down and a.hp == 0 and s._npc_due(a) - s.clock_step in range(10, 601), "stir delay without free stand")
			stirred += 1
		if stirred > 0: break
	check(C.DAILY_REANIMATION_CHANCE == 0.20 and stirred > 0, "midnight release observed")


func _dna() -> void:
	_room("dna")
	s.give_item(p, "dna_extractor")
	var first := _place(4)
	first.human_skills = ["construction"]
	var second := _place(5)
	second.zombie_skills = ["brain_rot"]
	var third := _place(6)
	check(s.player_action_target("attack", -1, {"classic_stack": true}) == 4
		and not s.dna_human_training(first), "untagged stack and no secret training")
	check(s.act("extract", 5).ok and p.xp == 4 and first.tagged_until == 1440
		and s.dna_human_training(first) and s.player_action_target("attack", -1, {"classic_stack": true}) == 5,
		"Rot fallback, rewarded tag and classic order")
	var report: Dictionary = s.messages.back().dna_report
	check(report.skills == first.human_skills + first.zombie_skills, "snapshot of both skill lists")
	var tech := _place(1)
	tech.human_skills = ["necro_employment"]
	s.give_item(tech, "dna_extractor")
	check(not s._try(tech, "extract", 4) and not s._try(tech, "extract", 5), "shared lock and Rot exclusion")
	_advance()
	check(s.act("extract", 4).ok and third.tagged_until == 1440 and p.xp == 8, "reusable extractor and fresh fallback")
	_advance()
	check(s.act("revive", 4).ok and first.tagged_until == 1440, "injection keeps tag")
	_advance(50)
	check(s._try(first, "stand") and first.tagged_until == 1440, "human stand keeps tag")
	s.die(first, 5)
	first.zombie_skills.append("ankle_grab")
	_advance(300)
	check(s.cost(first, "stand") == 6 and s._try(first, "stand") and first.hp == 50
		and first.tagged_until == 0 and first.tagged_skills.is_empty(), "zombie stand clears tag with reduced AP and Headshot")
	check(report.skills.size() == 2 and not report.skills.has("ankle_grab"), "historical DNA report unchanged")
	b.type = "necrotech_lab"
	b.generator = true
	b.fuel_until = 1500
	p.human_skills.append("necronet")
	check(s.act("scan").ok and s.scan_cells.size() == 81 and s.scan_cells[40].count == 1, "bounded scan")
	_advance(14399 - s.clock_step)
	check(third.tagged_until == 1440, "tag before midnight")
	_advance(1)
	check(third.tagged_until == 0 and third.tagged_skills.is_empty() and s.scan_cells[40].count == 1,
		"midnight clears current tags only")


func _supply() -> void:
	_room("search")
	b.type = "necrotech_lab"
	p.human_skills.append("necronet")
	check(is_equal_approx(s.item_search_chance(b, "syringe", p), 0.125) and not s.act("manufacture").ok, "unlit lab")
	b.generator = true
	b.fuel_until = 1920
	check(is_equal_approx(s.item_search_chance(b, "syringe", p), 0.175) and s.search_profile(b, p).chance == 0.28,
		"lit lab conditional dose yield")
	var uid := s.next_item_id
	check(s.act("manufacture").ok and p.ap == 30 and p.inventory.back().uid == uid and p.xp == 0, "manufacture")
	_advance(30)
	var other := _place(1)
	check(s.act("give", 1, {"uid": uid}).ok and s.item_by_uid(p, uid).is_empty()
		and s.item_by_uid(other, uid).kind == "syringe", "transfer one existing UID")
	b.type = "mall"
	p.human_skills.append("shopping")
	check(s.search_chance(b, p) == 0.26 and s.item_search_chance(b, "pistol", p, "drugstore") == 0.0, "lit mall store")
	b.generator = false
	b.ruin = 3
	check(s.search_chance(b, p) == 0.01, "dark before ruin")
	b.ruin = 0
	p.human_skills.append("bargain_hunting")
	check(s.search_chance(b, p) == 0.4, "intact mall exception")
	b.type = "hospital"
	check(s.search_chance(b, p) == 0.2, "unlit hospital")
	b.generator = true
	check(s.search_chance(b, p) == 0.3, "lit hospital")
	b.ruin = 1
	check(s.search_chance(b, p) == 0.1, "ransack")
	p.inside = false
	s.reindex()
	check(s.search_chance(b, p) == 0.05, "outside")
	p.inside = true
	s.reindex()
	b.ruin = 0
	var next := s.next_item_id
	var misses := 0
	for i in 20:
		_advance()
		var prior := s.next_item_id
		check(s.act("search").ok and p.xp == 0, "paid search without XP")
		if prior == s.next_item_id: misses += 1
		if misses > 0 and s.next_item_id > next: break
	check(misses > 0 and s.next_item_id > next, "both outcomes observed")
	_room("capacity", "Corpse")
	for i in 6: s.give_item(p, "toolbox")
	check(s.encumbrance(p) == 96 and s.acquisition_reason(p, "toolbox").is_empty(), "pre-acquisition check")
	s.give_item(p, "toolbox")
	check(s.encumbrance(p) == 112 and not s.acquisition_reason(p).is_empty(), "final item may cross limit")
	var a := _place(1)
	s.give_item(a, "candy")
	check(not s.acquisition_reason(a, "candy").is_empty(), "unique candy")


func _infrastructure() -> void:
	_room("ruin", "Corpse")
	p.zombie_skills.append("ransack")
	var h := _place(1)
	check(not s.act("ransack").ok, "standing defender")
	h.inside = false
	h.scout_site = b.id
	s.reindex()
	b.generator = true
	check(not s.act("ransack").ok, "generator blocks ransack")
	for i in 25:
		if not b.generator: break
		check(s.act("destroy_generator").ok, "paid generator attack")
		_advance()
	check(not b.generator and b.generator_hp == 0 and p.xp == 5, "destroy generator")
	for i in 5:
		check(not s.act("ruin").ok and s.act("ransack").ok and b.ransack_hits == i + 1 and p.xp == 6,
			"five ransacks, XP on first")
		_advance()
	check(s.act("ruin").ok and b.ruin == 3 and b.ruined_at == s.minute and h.scout_site == -1
		and s.scans.get("ruin.scouts") == 1, "real ruin timestamp and scout invalidation")
	_room("repair")
	b.type = "bank"
	b.ruin = 3
	b.ruined_at = s.minute
	check(not s.act("repair").ok and s.repair_cost_at(b, 1919) == 1 and s.repair_cost_at(b, 1920) == 2,
		"dark ruin and age boundary")
	s.give_item(p, "portable_generator")
	s.give_item(p, "fuel_can")
	check(s.act("generator").ok and b.generator_hp == 6, "install")
	b.generator_hp = 4
	_advance()
	check(not s.act("fuel").ok and s.act("repair_generator").ok and b.generator_hp == 6 and p.xp == 1, "repair generator")
	_advance()
	check(s.act("fuel").ok and s.powered_at(b, s.minute + 1439) and not s.powered_at(b, s.minute + 1440), "fuel expiry")
	var z := _place(4)
	_advance()
	check(not s.act("repair").ok, "standing zombie blocks repair")
	z.inside = false
	s.reindex()
	check(s.act("repair").ok and b.ruin == 0 and b.ruined_at == -1 and p.xp == 2, "completed structural repair")
	_room("barricade")
	check(s.act("barricade").ok and s.barricade_strength(b) == 1 and b.doors and p.xp == 0, "construction without XP")
	s.set_barricade_strength(b, 10)
	var base := s.barricade_build_chance(b)
	b.type = "bank"
	check(s.barricade_build_chance(b) == base / 2, "darkness")
	z = _place(4)
	_place(5)
	check(s.barricade_build_chance(b) == base / 4, "two interfering zombies")
	s.give_item(p, "crowbar")
	check(s.barricade_attack_stats(p, {"uid": s.item_kind(p, "crowbar").uid}).structural == 1.0
		and s.barricade_attack_stats(z).structural == 0.5, "structural roll")
	b.type = "hospital"
	s.set_barricade_strength(b, 3)
	for i in 49:
		if b.barricade == 1: break
		_advance(10)
		check(s._try(z, "break") and z.xp == int(b.barricade == 1), "only band descent awards XP")
	check(s.barricade_strength(b) == 1, "break through partial strength")


func _skills() -> void:
	_room("skills", "Private")
	p.xp = 400
	check(s.level(p) == 1 and s.skill_cost(p, "firearms") == 75 and s.skill_cost(p, "first_aid") == 150
		and s.skill_cost(p, "construction") == 100 and s.skill_cost(p, "headshot") == 100, "class prices and starting grant")
	check(not s.learn("headshot").is_empty() and not s.learn("surgery").is_empty() and p.xp == 400, "level and prerequisite")
	check(s.learn("lurching_gait").is_empty() and not s.has_skill(p, "lurching_gait")
		and s.learn("ankle_grab").is_empty() and s.has_skill(p, "ankle_grab") and s.level(p) == 3
		and p.xp == 200, "one pool, off-form purchase and cross-form use")
	var h := _place(1)
	h.human_skills.clear()
	h.job = "Doctor"
	h.xp = 75
	check(s.npc_planner._purchase(s, h, "first_aid") and h.xp == 0 and h.ap == 50
		and h.busy_until == s.now() + 1 and not s._try(h, "wait"), "zero AP purchase cooldown")
	_advance(10)
	s.give_item(h, "knife")
	check(s._try(h, "equip", -1, {"uid": h.inventory.back().uid}) and h.ap == 50 and not s._try(h, "wait"),
		"zero AP equip cooldown")
	_room("scout")
	p.human_skills.append("scout_safehouse")
	check(s.act("scout").ok and p.ap == 20 and s.cost(p, "move") == 1 and s.cost(p, "manufacture") == 20,
		"scout price and exceptions")
	for i in 6:
		_advance()
		check(s.act("wait").ok and p.ap == (20 if i < 5 else 19), "discount debited exactly five times")
	s.give_item(p, "map")
	var busy: float = p.busy_until
	check(s.act("view_map").ok and p.busy_until == busy and p.ap == 19, "map bypasses execution")


func _persistence() -> void:
	_room("debt")
	# Synthetic aged ruin. Resume at day 50 without replaying a campaign.
	s.minute += 50 * 1440
	s.clock_step = s.minute * 10
	s.clock_fraction = 0.375
	b.ruin = 3
	b.ruined_at = 480
	var h := _place(1)
	h.human_skills = ["construction"]
	s.give_item(h, "toolbox")
	check(s.repair_cost(b) == 51 and not s._try(h, "repair") and h.ap == 50, "age debt unaffordable to NPC")
	p.ap = 1
	check(s.act("repair").ok and p.ap == -50 and not s.act("wait").ok, "player may overdraw")
	_advance()
	check(s.begin_sleep().is_empty(), "debt recovery")
	var path := output.path_join("debt.json")
	s.scan("save.blocks", s.blocks.size())
	s.observer.begin_scope("serialization", s.clock_step)
	var saved := s.save_to(path)
	s.observer.end_scope("serialization")
	check(saved == OK, "isolated save")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(data.version == 10 and data.simulation_detail.is_empty() and data.rng == str(s.rng.state)
		and data.actors.size() == 7, "precise v10 payload")
	var before: Array = [s.clock_step, s.clock_fraction, str(s.rng.state), s.next_item_id, p.inventory[0].uid]
	var restored := Fixture.new(counters)
	restored.audit = true
	# Only reload this pass's freshly generated, ordinary fixture.
	check(restored.load_from(path).is_empty() and restored.isolated() and restored.integrity().is_empty(),
		"rebuild indexes from own save")
	check(restored.player().ap == -50 and not restored.resting and not restored.sleeping
		and [restored.clock_step, restored.clock_fraction, str(restored.rng.state), restored.next_item_id,
			restored.player().inventory[0].uid] == before, "debt, clock, RNG, UID persist and sleep clears")
	s.record("reload", -1, restored.fingerprint())
	check(restored.violations.is_empty() and restored.alternate_dispatches == 0, "restore remains isolated")
	totals.merge(restored.observer)


func _worker() -> void:
	_room("worker")
	p.ap = 49
	check(s.begin_sleep().is_empty(), "sleep ready")
	var worker := Worker.new()
	check(worker._rest_view(s, 300000).is_empty(), "no actor view while asleep")
	var started := worker.start(s, 2.0)
	check(started == OK, "handoff")
	if started != OK: return
	# No world reads or writes until join. Two seconds suffice for a full refill.
	var until := Time.get_ticks_msec() + 5000
	while worker.is_alive() and Time.get_ticks_msec() < until: OS.delay_msec(1)
	var remaining := worker.join()
	var update := worker.take_update(null)
	check(not worker.is_started() and remaining == 0.0 and s.clock_step == 5100 and not s.resting,
		"ownership returns on natural wake")
	# The final publication is after sleep clears. A rest view is then possible.
	check(update.get("sleeping") == false and update.get("ap") == 50 and update.get("clock_step") == 5100,
		"final publication reports wake")
	s.record("wake_view", -1, update.get("view", {}).get("blocks", {}).size())
	if counters: check("worker" in s.observer.threads.values(), "worker ID captured")
