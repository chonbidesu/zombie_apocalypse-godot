extends RefCounted
## Detached shadow worlds. Only the test oracle and explicit checkpoints
## can traverse the roster after generation.
const Fixture = preload("res://tests/pds/fixture.gd")
const Config = preload("res://scripts/pds/config.gd")
const Registry = preload("res://scripts/population_registry.gd")
const Ledger = preload("res://scripts/pds/ledger.gd")
const Codec = preload("res://scripts/pds/codec.gd")
const Cohorts = preload("res://scripts/pds/cohorts.gd")
const Random = preload("res://scripts/pds/random.gd")
const Owner = Ledger.Owner
const S = Registry.State
const ROOM := {"mode": "random", "width": 10, "height": 10, "counts": {"hospital": 100},
	"forts": 0, "zoos": 0, "malls": 0}
const N := 100000
var checks := 0
var failures := []
var results := {"operations": 0, "samples": [], "storage": [], "complete": false}
var checkpoints := []
var output: String


func _check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok and failures.is_empty():
		failures.append({"case": label, "operation": results.operations, "seed": Config.SEED})
	return ok


func _world(h: int, z: int, malton := false) -> Fixture:
	var s := Fixture.new(false)
	var options := {"mode": "malton"} if malton else ROOM.duplicate(true)
	options.survivors = h
	options.zombies = z
	_check(s.start(Config.SEED, "Volunteer", options).is_empty(), "generate")
	_check(s.isolated() and s.violations.is_empty() and s.alternate_dispatches == 0, "isolated")
	return s


func _place(s: Fixture, count: int, site := 44) -> void:
	s.audit = true
	for id in range(1, count + 1):
		var a: Dictionary = s.actors[id]
		a.x = s.blocks[site].x
		a.y = s.blocks[site].y
		a.inside = true
	s.reindex()
	s.audit = false


func _build(s: Fixture) -> Ledger:
	var l := Ledger.new()
	_check(l.build(s), "build")
	return l


func _encode(l: Ledger) -> PackedByteArray:
	l.allow_full_pass = true
	var data := Codec.encode_ledger(l)
	l.allow_full_pass = false
	return data


func _load(l: Ledger, data: PackedByteArray) -> Ledger:
	l.allow_full_pass = true
	var restored := Codec.decode_ledger(data, l)
	l.allow_full_pass = false
	return restored


func _archive(name: String, data: PackedByteArray) -> void:
	var path := output.path_join(name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not _check(file != null, "open " + name): return
	file.store_buffer(data)
	file.close()
	_check(FileAccess.get_file_as_bytes(path) == data, "retain " + name)


func _audit(l: Ledger, label: String) -> bool:
	l.allow_full_pass = true
	var error := l.audit()
	l.allow_full_pass = false
	return _check(error.is_empty(), label + " " + error)


func run(directory: String) -> void:
	output = directory
	_vectors()
	_boundaries()
	if failures.is_empty(): _claims()
	if failures.is_empty(): _fuzz()
	if failures.is_empty(): _measure()
	results.complete = failures.is_empty() and results.operations >= N and results.samples.size() == 40


func _vectors() -> void:
	_check(Random.draw(731021, 4800, 44, 1, 1, 1) == 1834739810, "rank vector")
	_check(Random.draw((5 << 32) + 98765, (2 << 32) + 12345, 159999, 0, 3, 5999) == 3463234090, "high words")
	_check(Random.draw(0, 0, 0, 0, 2, 0) == 3840218927, "zero vector")
	_check(Random.share(7, 1, 3, 0) == 3 and Random.share(7, 1, 3, 0xffffffff) == 2, "seeded rounding")


func _leg(l: Ledger, id: int, target: int) -> Array:
	return [id, l.generation(id), target, l.sites.epochs[target]]


func _boundaries() -> void:
	var empty := _build(_world(0, 0))
	_check(empty.population() == 0 and empty.sites.humans == 1 and empty.sites.spatial.size() == 1, "player alone")
	_check(empty.change_owner(0, 0, Owner.LOCAL, 4800) and empty.member(0).is_empty() \
		and not empty.transfer([], 4800) and not empty.transfer([[0, 0, 0, 1]], 4800) \
		and not empty.summarize(0, Vector3i.ZERO, 0, 1), "empty masks and ID zero")
	_check(_load(empty, _encode(empty)) != null, "empty ledger round trip")
	var s := _world(8, 4)
	_place(s, 12)
	s.actors[1].busy_until = 520.0
	s.actors[2].ap = 0
	s.actors[3].ap = 23
	s.actors[3].xp = 91
	s.actors[3].human_skills.append_array(["lab_experience", "construction"])
	s.give_item(s.actors[3], "syringe")
	s.give_item(s.actors[3], "toolbox")
	var l := _build(s)
	var k := Cohorts.key(l.member(1))
	_check(l.cohorts.groups[k].budget.technicians == 1 and l.cohorts.groups[k].budget.builders == 1 \
		and l.cohorts.groups[k].budget.ap == {50: 6, 23: 1, 0: 1}, "joint skills, stock and AP bands")
	_check(l.move_item(s.next_item_id - 2, 3, 2, 0, 0) and l.cohorts.groups[k].budget.technicians == 0,
		"a dose alone does not create a technician")
	_check(l.change_owner(44, 0, Owner.LOCAL, 4810), "first local attach")
	var ticket: Array = l.calendar.tickets[1].duplicate()
	_check(l.valid_ticket(1, ticket) and ticket[1] == 5200 and not l.calendar.tickets.has(2) \
		and not l.calendar.tickets.has(12), "busy, offline, dormant")
	_check(l.identify(s.actors[1]) and not l.identify(s.actors[3]), "exact local evidence only")
	var stale := _leg(l, 1, 45)
	_check(l.change_owner(44, 1, Owner.BLOCK, 4811) and l.calendar.tickets.is_empty() \
		and not l.valid_ticket(1, ticket) and not l.identify(s.actors[1]), "cancel even a retained ticket")
	var touched := l.affected
	_check(l.change_owner(44, 2, Owner.NEIGHBOURHOOD, 4811) and l.affected == touched, "remote mask only")
	_check(l.change_owner(44, 3, Owner.LOCAL, 4812) and not l.valid_ticket(1, ticket) \
		and l.calendar.tickets[1][1] == ticket[1], "re-entry keeps deadline and invalidates generation")
	var before := _encode(l)
	var leg := _leg(l, 1, 45)
	_check(not l.transfer([leg, stale], 4813) and not l.transfer([stale], 4813) \
		and not l.transfer([leg, _leg(l, 2, 45).slice(0, 3) + [123]], 4813) \
		and not l.transfer([leg], 4811) and not l.change_owner(44, 1, Owner.BLOCK, 4812), "reject stale batch")
	_check(not l.apply_counts([leg + [S.DORMANT, true, true, 50, 0, 0]], 4813) \
		and not l.move_item(1, 0, 2, 0, 0) and not l.commit_once(0, 1), "bad state and player exclusion")
	var slot: Array = l.cohorts.slots[1].duplicate()
	l.cohorts.slots[1][2] = 123
	l.allow_full_pass = true
	_check(not l.audit().is_empty() and not l.transfer([leg], 4813), "corrupted inverse rejected")
	l.allow_full_pass = false
	l.cohorts.slots[1] = slot
	_check(l.checkpoint_members().is_empty() and l.blocked_passes == 1, "unlabelled full scan blocked")
	_check(before == _encode(l), "rejections atomic")
	_invalid_loads(l, before)
	_audit(l, "rejected operations")
	var duplicate: Dictionary = s.actors[1].inventory[0].duplicate()
	s.actors[2].inventory.append(duplicate)
	_check(not Ledger.new().build(s), "duplicate generated UID")


func _invalid_loads(l: Ledger, before: PackedByteArray) -> void:
	var bad := [before.slice(0, 20), before.slice(0, before.size() - 1)]
	for i in 15:
		var d: Dictionary = bytes_to_var(before.slice(32))
		match i:
			0: d.format = "unknown"
			1: d.members[1].id = 0
			2: d.members[1].state = 7
			3: d.members[2].site = -1
			4: d.members.pop_back()
			5: d.epochs[44] = d.revision + 1
			6: d.mask[0] = 3
			7: d.items[2].item.uid = 1
			8: d.items[2].holder = 123
			9: d.anchors[1].observed.first = "changed"
			10: d.anchors[1].identified = d.now + 1
			11: d.members[1].stock.x += 1
			12: d.members[2].pending = 2
			13: d.history.x = 1
			14: d.members[1].cursor = d.now + 1
		bad.append(Codec.pack_checkpoint(d))
	for trial in bad:
		_check(_load(l, trial) == null and _encode(l) == before, "invalid load must be detached")
	results.invalid_loads = bad.size()


func _claims() -> void:
	var s := _world(16, 0)
	_place(s, 16)
	var l := _build(s)
	var rng_before: int = s.rng.state
	l.change_owner(44, 0, Owner.LOCAL, 4800)
	for id in [1, 2, 8, 15]:
		_check(l.identify(s.actors[id]), "anchor generation identity")
	l.change_owner(44, 1, Owner.NEIGHBOURHOOD, 4805)
	var k := Cohorts.key(l.member(1))
	var pools: Array = l.cohorts.groups[k].pools
	_check(pools[0].size() == 12 and pools[1].size() == 4, "two exclusive pools")
	_check(l.cohorts.reserve_capacity(k, 0, 4805, 1).is_empty() \
		and l.cohorts.reserve_capacity(k, 17, 4805, 1).is_empty(), "withdrawal limits")
	var chosen := l.cohorts.reserve_capacity(k, 5, 4805, 1)
	_check(l.summarize(k, Vector3i(113, 29, 7), 5, 1), "five finds in seven searches")
	var checkpoint := _encode(l)
	_archive("pending-claims.bin", checkpoint)
	_check(not l.summarize(k, Vector3i(1, 1, 1), 1, 1) and not l.summarize(k, Vector3i.ONE, 2, 2) \
		and not l.summarize(k, Vector3i(0, 0, 17), 17, 2) and _encode(l) == checkpoint, "overspend or duplicate episode")
	var other := _load(l, checkpoint)
	if not _check(other != null and _encode(other) == checkpoint, "persist outstanding claims"): return
	var odd := []
	for id in range(1, 17, 2): odd.append(_leg(other, id, 45))
	_check(other.transfer(odd, 4810), "split claims")
	var part: Dictionary = other.cohorts.groups[Cohorts.key(other.member(1))]
	_check(part.budget.pending + other.cohorts.groups[k].budget.pending == 5, "claims travel once")
	_audit(other, "split")
	var back := []
	for id in range(15, 0, -2): back.append(_leg(other, id, 44))
	_check(other.transfer(back, 4810) and other.cohorts.groups[k].history == Vector3i(113, 29, 7),
		"rejoin all shares")
	_check(other.cohorts.reserve_capacity(k, 5, 4805, 1) == chosen, "slot order independent rank")
	var opening_kits: int = l.cohorts.groups[k].budget.kits
	for trial in [l, other]:
		var order := range(1, 17)
		if trial == other: order.reverse()
		for id in order:
			var uid: int = trial.resolve(id)
			var expected: int = s.next_item_id + chosen.find(id) if id in chosen else 0
			_check(uid == expected and trial.commit_once(id, uid) == (uid != 0), "rank allocation")
			_check(trial.resolve(id) == uid and not trial.commit_once(id, uid), "read idempotence")
		_check(trial.cohorts.groups[k].budget.pending == 0 and trial.continuity.committed == 5 \
			and trial.cohorts.groups[k].budget.kits == opening_kits + 5, "exactly five")
		_audit(trial, "resolved")
	_check(l.continuity.items == other.continuity.items and l.continuity.anchors == other.continuity.anchors,
		"reverse queries and split do not change assignment or observation")
	_check(l.summarize(k, Vector3i(1, 1, 1), 1, 2), "new episode")
	var slice_ids := l.cohorts.reserve_capacity(k, 16, 4810, 3)
	for id in slice_ids:
		_check(l.transfer([_leg(l, id, 45)], 4810), "withdraw including final member")
		_audit(l, "drain")
	_check(not l.cohorts.groups.has(k) and l.cohorts.reserve_capacity(k, 1, 4810, 4).is_empty(),
		"no overdraw after closing")
	_check(l.change_owner(45, 0, Owner.LOCAL, 4820) and l.continuity.committed == 6, "promotion settles leftover")
	_check(l.continuity.anchors[1].identified == 4800 and l.continuity.anchors[1].frozen == 4805 \
		and l.continuity.anchors[1].observed == s.actors[1] and s.rng.state == rng_before,
		"observation, demotion and resolution clocks remain distinct")
	_audit(l, "final claims")
	var restored := _load(l, _encode(l))
	_check(restored != null and restored.continuity.items == l.continuity.items \
		and restored.resolve(2) > 0 and not restored.commit_once(2, restored.resolve(2)),
		"committed claims cannot replay after reload")
	results.chosen = chosen


# Independent slow model. Apply externally specified postconditions to the
# ordinary actor records. Rebuild the registry only at labelled checkpoints.
func _oracle(l: Ledger, s: Fixture, mask: PackedByteArray, anchors: Dictionary) -> bool:
	if not _audit(l, "checkpoint"): return false
	s.audit = true
	s.reindex()
	var valid := s.integrity().is_empty()
	s.audit = false
	var census := s.population_registry.counts()
	var bins := []
	for key in Registry.COUNT_KEYS: bins.append(census[key])
	var area := [0, 0, 0]
	var totals := [0, 0, 0]
	var humans := 0
	var budgets := {}
	var by_site := {}
	var distant := {}
	var held := {}
	for tier in mask: area[tier] += 1
	for a in s.actors:
		humans += int(a.human)
		var stock := Vector4i.ZERO
		var kits := 0
		for item in a.inventory:
			if held.has(item.uid) or l.continuity.items[item.uid] != {"holder": a.id, "item": item}: return false
			held[item.uid] = true
			stock.x += 1
			stock.y += item.ammo
			stock.z += int(item.kind == "syringe")
			stock.w += int(item.kind == "toolbox")
			kits += int(item.kind == "first_aid_kit")
		if a.id == 0: continue
		var r := s.population_registry.membership(a.id)
		var m := l.member(a.id)
		if m.site != r.site or m.state != r.state or m.inside != r.inside or m.seeking != r.seeking \
				or m.owner != mask[r.site] or m.hp != a.hp or m.stock != stock \
				or m.ready != a.ready_at * 10 or m.busy != roundi(a.busy_until * 10): return false
		var due: bool = mask[r.site] == Owner.LOCAL and not a.dormant and not s.npc_is_offline(a)
		if l.calendar.tickets.has(a.id) != due: return false
		if due and l.calendar.tickets[a.id] != [m.epoch, Array([m.last + 1, s._npc_due(a), m.ready, m.busy]).max()]:
			return false
		totals[mask[r.site]] += 1
		if mask[r.site] == Owner.NEIGHBOURHOOD:
			var cell := Vector2i(floori(a.x / 10.0), floori(a.y / 10.0))
			if not distant.has(cell):
				distant[cell] = {"total": 0, "bins": [0, 0, 0, 0, 0, 0, 0], "seeking": 0}
			distant[cell].total += 1
			distant[cell].bins[r.state] += 1
			distant[cell].seeking += int(r.seeking)
		if not by_site.has(r.site):
			by_site[r.site] = {"total": 0, "bins": [0, 0, 0, 0, 0, 0, 0], "inside": 0, "seeking": 0}
		var block: Dictionary = by_site[r.site]
		block.total += 1
		block.bins[r.state] += 1
		block.inside += int(a.inside)
		block.seeking += int(r.seeking)
		var k: int = r.site * 16 + 2 * r.state + int(a.inside)
		if not budgets.has(k):
			budgets[k] = {"ap": {}, "xp": {}, "hp": {}, "stock": Vector4i.ZERO,
				"technicians": 0, "builders": 0, "kits": 0, "pending": 0}
		var b: Dictionary = budgets[k]
		for field in ["ap", "xp", "hp"]: b[field][a[field]] = b[field].get(a[field], 0) + 1
		b.stock += stock
		b.kits += kits
		if a.human and not a.down:
			if stock.z > 0 and "lab_experience" in a.human_skills: b.technicians += 1
			if stock.w > 0 and "construction" in a.human_skills: b.builders += 1
		var slot: Array = l.cohorts.slots[a.id]
		if slot[0] != k or slot[1] != int(anchors.has(a.id)) or l.cohorts.groups[k].pools[slot[1]][slot[2]] != a.id:
			return false
	for k in budgets:
		if l.cohorts.groups[k].budget != budgets[k]: return false
	return valid and l.sites.spatial == s.spatial and l.sites.humans == humans and l.sites.seeking == census.seeking \
		and l.sites.neighbourhoods == distant \
		and l.sites.city == bins and l.sites.occupied == by_site and l.sites.mask == mask \
		and l.sites.area == area and l.sites.residents == totals and l.continuity.anchors == anchors \
		and held.size() + 1 == l.continuity.items.size() and budgets.size() == l.cohorts.groups.size() \
		and s.violations.is_empty() and s.alternate_dispatches == 0


func _challenge(l: Ledger, id: int, target: int, data: PackedByteArray) -> bool:
	var bad: Dictionary = bytes_to_var(data.slice(32))
	var duplicate: int = 1 + id % (bad.items.size() - 1)
	bad.items[duplicate].item.uid = (duplicate % (bad.items.size() - 1)) + 1
	if _load(l, Codec.pack_checkpoint(bad)) != null: return false
	var leg := _leg(l, id, target)
	var slot: Array = l.cohorts.slots[id]
	var saved: int = slot[2]
	slot[2] = -1
	var rejected := not l.transfer([leg], l.now)
	slot[2] = saved
	leg[1] -= 1
	return rejected and not l.transfer([leg], l.now) and not l.transfer([_leg(l, 0, target)], l.now) \
		and not l.transfer([], l.now) and not l.transfer([_leg(l, id, target), _leg(l, id, target)], l.now) \
		and _encode(l) == data


func _fuzz() -> void:
	var s := _world(16, 16)
	_place(s, 32)
	var l := _build(s)
	var rng := RandomNumberGenerator.new()
	rng.seed = Config.SEED
	var mask := l.sites.mask.duplicate()
	var anchors := {}
	var types := {"state": 0, "item": 0, "move": 0, "simultaneous": 0, "owner": 0, "roundtrip": 0}
	var bins := [0, 0, 0, 0, 0, 0, 0]
	var world_rng: int = s.rng.state
	var traded := {}
	for id in [1, 2]:
		for item in s.actors[id].inventory: traded[item.uid] = id
	var uids := traded.keys()
	var sites := [44, 45, 54, 55]
	var ops := 0
	var touches := 0
	var passes := 0
	var step := 4800
	_check(l.change_owner(44, 0, Owner.LOCAL, step), "prepare anchors")
	mask[44] = Owner.LOCAL
	for id in [1, 2, 5, 10, 17, 25]:
		_check(l.identify(s.actors[id]), "record anchor")
		anchors[id] = {"observed": s.actors[id].duplicate(true), "identified": step, "frozen": step}
	if not _check(_oracle(l, s, mask, anchors), "initial oracle"): return
	for i in range(1, N + 1):
		var scans := l.full_passes
		var id := rng.randi_range(3, 32)
		var a: Dictionary = s.actors[id]
		var site: int = a.y * 10 + a.x
		var dest: int = sites[(sites.find(site) + rng.randi_range(1, 3)) % 4]
		var roll := rng.randi_range(0, 99)
		var ok := false
		step += rng.randi_range(0, 1)
		if i % 1000 == 0:
			var data := _encode(l)
			if not _check(_challenge(l, id, dest, data), "rejected operations unchanged"): return
			var loaded := _load(l, data)
			if not _check(loaded != null and _encode(loaded) == data, "exact round trip"): return
			ops += l.cohorts.bucket_ops
			touches += l.affected
			passes += l.full_passes
			l = loaded
			types.roundtrip += 1
			ok = true
		elif roll < 30:
			var state := rng.randi_range(0, 6)
			bins[state] += 1
			a.dormant = state == S.DORMANT
			a.down = state >= S.DOWNED
			a.human = state in [S.SURVIVOR_INSIDE, S.SURVIVOR_OUTSIDE, S.REVIVIFYING]
			a.inside = rng.randi_range(0, 1) == 1 if a.down else state % 2 == 0
			a.wants_revive = not a.human and rng.randi_range(0, 1) == 1
			a.hp = 0 if a.down else rng.randi_range(1, 50)
			a.ready_at = floori(step / 10.0) + (5 if a.human else 30) if a.down else 0
			a.busy_until = (step + 10) / 10.0
			ok = l.apply_counts([_leg(l, id, site) + [state, a.inside, a.wants_revive and not a.down,
				a.hp, a.ready_at * 10, step + 10]], step)
			types.state += 1
		elif roll < 45:
			# Exact synthetic handover of one known UID. This is a postcondition,
			# not execution of a remote "give" command.
			var uid: int = uids[rng.randi_range(0, uids.size() - 1)]
			var holder: int = traded[uid]
			var target := 3 - holder
			ok = l.move_item(uid, holder, target, l.generation(holder), l.generation(target))
			var from: Dictionary = s.actors[holder]
			var item := s.item_by_uid(from, uid)
			from.inventory.erase(item)
			if from.equipped == uid: from.equipped = -1
			s.actors[target].inventory.append(item)
			traded[uid] = target
			types.item += 1
		elif roll < 65:
			var changed: int = sites[rng.randi_range(0, 3)]
			var desired := (mask[changed] + rng.randi_range(1, 2)) % 3
			if mask[changed] == Owner.LOCAL:
				for known in anchors:
					if s.current_block(s.actors[known]).id == changed: anchors[known].frozen = step
			mask[changed] = desired
			ok = l.change_owner(changed, l.sites.epochs[changed], desired, step)
			types.owner += 1
		else:
			var legs := [_leg(l, id, dest)]
			if roll >= 85:
				var second := 3 + ((id - 3 + rng.randi_range(1, 29)) % 30)
				var next_site: int = s.current_block(s.actors[second]).id
				if site != next_site: legs[0] = _leg(l, id, next_site)
				legs.append(_leg(l, second, site if site != next_site else dest))
				types.simultaneous += 1
			else:
				types.move += 1
			ok = l.transfer(legs, step)
			for leg in legs:
				var actor: Dictionary = s.actors[leg[0]]
				if anchors.has(actor.id) and mask[s.current_block(actor).id] == Owner.LOCAL and mask[leg[2]] != Owner.LOCAL:
					anchors[actor.id].frozen = step
				actor.x = leg[2] % 10
				actor.y = floori(leg[2] / 10.0)
		if not _check(ok and (i % 1000 == 0 or l.full_passes == scans) and l.blocked_passes == 0,
				"seeded operation %d roll %d" % [i, roll]): return
		results.operations = i
		if i % 250 == 0:
			if not _check(_oracle(l, s, mask, anchors), "independent scan"): return
			var bytes := _encode(l)
			if i == N: _archive("final-ledger.bin", bytes)
			checkpoints.append({"i": i, "rng": str(rng.state), "hash": bytes.slice(0, 32).hex_encode(),
				"bins": l.sites.city.duplicate(), "seeking": l.sites.seeking, "owners": l.sites.residents.duplicate()})
	_check(s.rng.state == world_rng and not bins.has(0) and not types.values().has(0), "coverage and RNG isolation")
	results.fuzz = {"types": types, "states": bins, "checkpoints": checkpoints.size(), "bucket_ops": ops,
		"affected": touches, "labelled_passes": passes + l.full_passes, "traded_uids": uids.size(),
		"challenges": types.roundtrip, "final": checkpoints.back().hash}


func _measure() -> void:
	for n in [250, 4000]:
		var s := _world(n >> 1, n >> 1, true)
		var before := OS.get_static_memory_usage()
		var l := _build(s)
		var memory := OS.get_static_memory_usage() - before
		var singletons := 0
		var buckets := l.cohorts.groups.size()
		for g in l.cohorts.groups.values():
			if g.ranks.size() == 1: singletons += 1
		var lone := 0
		for c in l.sites.neighbourhoods.values():
			if c.total == 1: lone += 1
		var encoded := _encode(l)
		results.storage.append({"n": n, "groups": buckets, "singletons": singletons,
			"neighbourhoods": l.sites.neighbourhoods.size(), "lone_neighbourhoods": lone,
			"singleton_fraction": float(singletons) / buckets, "occupied": l.sites.occupied.size(),
			"live_bytes": memory, "live_per_id": float(memory) / n, "encoded_bytes": encoded.size(),
			"encoded_per_id": float(encoded.size()) / n, "hash": encoded.slice(0, 32).hex_encode()})
		if not _check(_oracle(l, s, l.sites.mask.duplicate(), {}), "natural opening"): return
		var pair := _empty_pair(s)
		if not _check(pair >= 0, "two adjacent empty sites"): return
		# Same cohort shape for each density. All ticket and inventory work
		# stays in generation, outside the ledger timing window.
		_place(s, 32, pair)
		l = _build(s)
		var rng_before: int = s.rng.state
		var event_count := s.events.size()
		var batches := [0, 1, 8, 32]
		for batch in batches: _sample(l, pair, batch, 128)
		var baseline := l.full_passes
		for rep in Config.REPETITIONS:
			for j in batches.size():
				var batch: int = batches[(rep + j) % batches.size()]
				var index: int = results.samples.size()
				if not _signal(index, "ready", "go"): return
				var sample := _sample(l, pair, batch, 32768 if batch == 0 else 4096)
				if not _signal(index, "done", "ack"): return
				results.samples.append(sample)
				if not _check(sample.accepted == sample.n and sample.affected == sample.n * batch \
						and sample.bucket_ops == 2 * sample.affected and sample.spatial_ops == sample.bucket_ops \
						and l.full_passes == baseline and l.blocked_passes == 0, "affected work only"): return
		_check(s.rng.state == rng_before and s.events.size() == event_count and s.violations.is_empty(),
			"no game callbacks, RNG, planner, AP or inventory visits")
		if not _check(_oracle(l, s, l.sites.mask.duplicate(), {}), "closed transfer cycles"): return
		results.storage.back().final_hash = _encode(l).slice(0, 32).hex_encode()


func _empty_pair(s: Fixture) -> int:
	for b in s.blocks:
		if b.x + 1 < s.width and not s.spatial.has(b.id) and not s.spatial.has(b.id + 1): return b.id
	return -1


func _sample(l: Ledger, pair: int, batch: int, work: int) -> Dictionary:
	@warning_ignore("integer_division")
	var n := work / maxi(1, batch)
	var affected := l.affected
	var ops := l.cohorts.bucket_ops
	var spatial := l.sites.bucket_ops
	var created := l.cohorts.created
	var accepted := 0
	var begin := Time.get_ticks_usec()
	for i in n:
		if batch == 0:
			var owner := Owner.BLOCK if i % 2 == 0 else Owner.NEIGHBOURHOOD
			accepted += int(l.change_owner(pair, l.sites.epochs[pair], owner, l.now))
		else:
			var target := pair + 1 - i % 2
			var legs := []
			for id in range(1, batch + 1): legs.append(_leg(l, id, target))
			accepted += int(l.transfer(legs, l.now))
	var elapsed := Time.get_ticks_usec() - begin
	return {"mode": "%d-%d" % [l.population(), batch], "n": n, "accepted": accepted,
		"batch": batch, "usec": elapsed, "us_per_batch": float(elapsed) / n,
		"affected": l.affected - affected, "bucket_ops": l.cohorts.bucket_ops - ops,
		"spatial_ops": l.sites.bucket_ops - spatial, "created": l.cohorts.created - created, "rows": 0}


func _signal(index: int, write: String, wait_for: String) -> bool:
	if OS.get_environment("PDS_CPU_HANDSHAKE") != "1": return true
	var prefix := output.path_join("%02d." % index)
	var marker := FileAccess.open(prefix + write, FileAccess.WRITE)
	if marker == null: return _check(false, "sampler marker")
	marker.close()
	var deadline := Time.get_ticks_msec() + 15000
	while not FileAccess.file_exists(prefix + wait_for):
		if Time.get_ticks_msec() > deadline: return _check(false, "missing sampler " + wait_for)
		OS.delay_msec(1)
	return true
