extends RefCounted
## PdsLedger. One writer, isolated Stage 2 transactions only. Inputs are
## generated records or synthetic *completed* effects, never action requests.
const Registry = preload("res://scripts/population_registry.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Sites = preload("res://scripts/pds/sites.gd")
const Calendar = preload("res://scripts/pds/calendar.gd")
const Cohorts = preload("res://scripts/pds/cohorts.gd")
const Continuity = preload("res://scripts/pds/continuity.gd")
const S = Registry.State
const Owner = Sites.Owner
const MAX_STEP := 0x3fffffffffffffff

var sites := Sites.new()
var calendar := Calendar.new()
var cohorts := Cohorts.new()
var continuity := Continuity.new()
var size: Vector2i
var player_site: int
var player_human: bool
var start: int
var now: int
var revision := 0
var _members := [{}] # zero is deliberately not a token
var _writing := false
var allow_full_pass := false
var full_passes := 0
var blocked_passes := 0
var affected := 0


func build(sim) -> bool:
	if not continuity.origins.is_empty() or sim.actors.size() != sim._roster_size: return false
	size = Vector2i(sim.width, sim.height)
	start = sim.clock_step
	now = start
	cohorts.world = sim.world_seed
	player_human = sim.player().human
	player_site = sim.current_block(sim.player()).id
	sites.setup(size, start, player_site, player_human)
	continuity.first_find = sim.next_item_id
	continuity.items.resize(sim.next_item_id)
	for a in sim.actors:
		if not Registry.valid_location(a, size) or not continuity.register(a): return false
		if a.id == 0: continue
		var stock := Vector4i.ZERO
		var kits := 0
		for item in a.inventory:
			stock += Cohorts.stock_delta(item)
			kits += int(item.kind == "first_aid_kit")
		var m := {"id": a.id, "site": a.y * size.x + a.x, "inside": a.inside,
			"state": Registry.classify(a), "seeking": a.wants_revive and not a.down and not a.human,
			"hp": a.hp, "stock": stock, "kits": kits, "changed": start, "revision": 0,
			"ready": a.ready_at * Catalog.CLOCK_STEPS_PER_MINUTE if a.down else 0,
			"busy": ceili(a.busy_until * Catalog.CLOCK_STEPS_PER_MINUTE - 0.00001),
			"think": sim._npc_due(a), "parked": sim.npc_is_offline(a),
			"pending": 0, "resolved": 0, "cursor": start}
		if not valid_member(m, a.id) or (a.dormant and (a.human or not a.down)): return false
		_members.append(m)
		_attach(m, Vector3i.ZERO)
	return sites.spatial == sim.spatial and continuity.items.count(null) == 1


func population() -> int:
	return _members.size() - 1


func _has(id: int) -> bool:
	return id > 0 and id < _members.size()


func _epoch(m: Dictionary) -> int:
	return maxi(m.revision, sites.epochs[m.site])


func _last(m: Dictionary) -> int:
	return maxi(m.changed, sites.changed[m.site])


func generation(id: int) -> int:
	return _epoch(_members[id]) if _has(id) else -1


func member(id: int) -> Dictionary:
	if not _has(id): return {}
	var m: Dictionary = _members[id]
	var result := m.duplicate()
	result.owner = sites.mask[m.site]
	result.epoch = _epoch(m)
	result.last = _last(m)
	return result


func _indexed(m: Dictionary) -> bool:
	return cohorts.indexed(m, continuity.anchors.has(m.id)) and sites.contains(m)


func _attach(m: Dictionary, part: Vector3i) -> void:
	sites.index(m, 1)
	cohorts.merge(m, continuity.origins[m.id], continuity.anchors.has(m.id), part)
	if sites.mask[m.site] == Owner.LOCAL: calendar.attach_local(m, _epoch(m), _last(m))


func _withdraw(m: Dictionary) -> Vector3i:
	calendar.cancel(m.id)
	sites.index(m, -1)
	return cohorts.split(m, continuity.origins[m.id], now)


func _can_write(step: int) -> bool:
	return not _writing and step >= now and step < MAX_STEP


func change_owner(site: int, expected_epoch: int, desired: int, step: int) -> bool:
	if not _can_write(step) or site < 0 or site >= sites.mask.size() or desired not in Owner.values() \
			or sites.epochs[site] != expected_epoch or sites.mask[site] == desired: return false
	var old := sites.mask[site]
	var local := old == Owner.LOCAL or desired == Owner.LOCAL
	var ids: Array = sites.spatial.get(site, [])
	if local:
		for id in ids:
			if id != 0 and (not _has(id) or _members[id].site != site or not _indexed(_members[id])):
				return false
	_writing = true
	now = step
	revision += 1
	# Remote-to-remote changes move a site slice by indirection, including
	# every claim and budget. No resident visits or camera-induced rerolls.
	sites.remap(site, desired, revision, step)
	if local:
		for id in ids:
			if id == 0: continue
			affected += 1
			if old == Owner.LOCAL:
				calendar.cancel(id)
				continuity.freeze(id, step)
			else:
				var m: Dictionary = _members[id]
				if m.pending > 0: commit_once(id, m.pending)
				calendar.attach_local(m, revision, step)
	_writing = false
	return true


func valid_ticket(id: int, ticket: Array) -> bool:
	return _has(id) and sites.mask[_members[id].site] == Owner.LOCAL \
		and calendar.valid(id, ticket) and ticket[0] == _epoch(_members[id])


func identify(a: Dictionary) -> bool:
	if _writing or not _has(a.id): return false
	var m: Dictionary = _members[a.id]
	if sites.mask[m.site] != Owner.LOCAL or not _indexed(m) or not continuity.matches(a, m, size.x):
		return false
	if not continuity.anchors.has(m.id): cohorts.identify(m)
	continuity.identify(a, now)
	return true


func move_item(uid: int, source: int, target: int, source_epoch: int, target_epoch: int) -> bool:
	if _writing or not _has(source) or not _has(target) or source == target \
			or uid <= 0 or uid >= continuity.items.size(): return false
	var record = continuity.items[uid]
	if record == null or record.holder != source: return false
	var a: Dictionary = _members[source]
	var b: Dictionary = _members[target]
	if _epoch(a) != source_epoch or _epoch(b) != target_epoch or a.site != b.site \
			or a.inside != b.inside or not _indexed(a) or not _indexed(b): return false
	var delta := Cohorts.stock_delta(record.item)
	for m in [a, b]:
		var budget: Dictionary = cohorts.groups[Cohorts.key(m)].budget
		var origin: Dictionary = continuity.origins[m.id]
		Cohorts.supplies(budget, m, origin, -1)
		m.stock += delta if m.id == target else -delta
		if record.item.kind == "first_aid_kit": m.kits += 1 if m.id == target else -1
		Cohorts.supplies(budget, m, origin, 1)
	record.holder = target
	return true


func summarize(k: int, delta: Vector3i, finds: int, sequence: int) -> bool:
	if _writing or not cohorts.groups.has(k) or sites.mask[k >> 4] == Owner.LOCAL: return false
	var g: Dictionary = cohorts.groups[k]
	if finds > 0 and ((k >> 1) & 7) > S.SURVIVOR_OUTSIDE: return false
	var ids := cohorts.reserve_capacity(k, finds, now, sequence)
	if ids.size() != finds: return false
	for id in ids:
		var m: Dictionary = _members[id]
		if not _indexed(m) or m.pending > 0: return false
	if not continuity.summarize(g, delta, finds, sequence): return false
	for id in ids: continuity.reserve(_members[id])
	return true


func resolve(id: int) -> int:
	return continuity.resolve(_members[id]) if _has(id) else 0


func commit_once(id: int, uid: int) -> bool:
	if not _has(id): return false
	var m: Dictionary = _members[id]
	return continuity.commit_once(m, cohorts.groups[Cohorts.key(m)], uid, now)


# Each leg is [id, expected generation, destination, destination mask epoch].
# No routing, movement pricing or action execution is authorized by this API.
func transfer(legs: Array, step: int) -> bool:
	var effects := []
	for leg in legs:
		if not leg is Array or leg.size() != 4 or not leg[0] is int or not _has(leg[0]): return false
		var m: Dictionary = _members[leg[0]]
		effects.append(leg + [m.state, m.inside, m.seeking, m.hp, m.ready, m.busy])
	return apply_counts(effects, step)


# A complete post-effect row adds state, compartment, seeker, HP, ready and
# busy steps. Validate the entire snapshot before any withdrawal. No callbacks
# or publication between withdrawal and attachment.
func apply_counts(effects: Array, step: int) -> bool:
	if not _can_write(step) or effects.is_empty(): return false
	var by_id := {}
	for row in effects:
		if not row is Array or row.size() != 10 or not row[0] is int or not _has(row[0]) \
				or by_id.has(row[0]) or not row[2] is int or row[2] < 0 or row[2] >= sites.mask.size() \
				or not row[1] is int or not row[3] is int or row[3] != sites.epochs[row[2]]: return false
		var m: Dictionary = _members[row[0]]
		if row[1] != _epoch(m) or not _indexed(m): return false
		var next := m.duplicate()
		next.site = row[2]
		next.state = row[4]
		next.inside = row[5]
		next.seeking = row[6]
		next.hp = row[7]
		next.ready = row[8]
		next.busy = row[9]
		if not valid_member(next, m.id) or next.busy < m.busy: return false
		by_id[m.id] = next
	var ids := by_id.keys()
	ids.sort()
	_writing = true
	now = step
	revision += 1
	var parts := []
	for id in ids:
		var old: Dictionary = _members[id]
		if sites.mask[old.site] == Owner.LOCAL and sites.mask[by_id[id].site] != Owner.LOCAL:
			continuity.freeze(id, step)
		parts.append(_withdraw(old))
	for i in ids.size():
		var m: Dictionary = by_id[ids[i]]
		m.revision = revision
		m.changed = now
		_members[m.id] = m
		_attach(m, parts[i])
		if sites.mask[m.site] == Owner.LOCAL and m.pending > 0: commit_once(m.id, m.pending)
	affected += ids.size()
	_writing = false
	return true


func valid_member(m: Dictionary, id: int) -> bool:
	for field in ["id", "site", "state", "hp", "ready", "busy", "think", "changed", "revision",
			"cursor", "resolved", "pending"]:
		if not m.get(field) is int or m[field] < 0 or m[field] > MAX_STEP: return false
	if m.size() != 17 or m.id != id or m.site >= sites.mask.size() or m.state >= Sites.BINS.size() \
			or not m.get("inside") is bool or not m.get("seeking") is bool or not m.get("parked") is bool \
			or not m.get("stock") is Vector4i or not m.get("kits") is int or m.kits < 0 or m.kits > m.stock.x \
			or m.revision > revision or m.changed < start or m.changed > now \
			or m.cursor < start or m.cursor > now or m.hp > 60: return false
	if m.state < S.DOWNED and (m.inside != (m.state % 2 == 0) or m.ready != 0): return false
	if m.seeking and m.state not in [S.ZOMBIE_INSIDE, S.ZOMBIE_OUTSIDE]: return false
	return (m.hp == 0) == (m.state >= S.DOWNED)


# Full traversals require an explicit checkpoint window, including the codec.
func checkpoint_members() -> Array:
	if _writing or not allow_full_pass:
		blocked_passes += 1
		return []
	full_passes += 1
	return _members.duplicate(true)


func _restore_member(m: Dictionary) -> void:
	_members.append(m)
	_attach(m, Vector3i.ZERO)


func audit() -> String:
	var all := checkpoint_members()
	if all.is_empty(): return "full pass disabled"
	if all.size() != continuity.origins.size() or cohorts.slots.size() != population(): return "roster"
	var expected := Sites.new()
	expected.setup(size, start, player_site, player_human)
	for site in sites.mask.size():
		if sites.mask[site] not in Owner.values(): return "mask"
		expected.remap(site, sites.mask[site], sites.epochs[site], sites.changed[site])
	var rebuilt := Cohorts.new()
	rebuilt.world = cohorts.world
	var due := Calendar.new()
	var stock := []
	stock.resize(all.size())
	stock.fill(Vector4i.ZERO)
	var kits := PackedInt32Array()
	kits.resize(all.size())
	var reserved := {}
	var resolved := {}
	var unbound := Vector3i.ZERO
	for id in continuity.anchors:
		if not id is int or not _has(id) or not continuity.valid_anchor(id, start, now, size): return "anchor"
	for id in range(1, all.size()):
		var m: Dictionary = all[id]
		if not valid_member(m, id) or not _indexed(m): return "membership %d" % id
		expected.index(m, 1)
		rebuilt.merge(m, continuity.origins[id], continuity.anchors.has(id), Vector3i.ZERO)
		if sites.mask[m.site] == Owner.LOCAL: due.attach_local(m, _epoch(m), _last(m))
		if m.pending:
			if m.pending < continuity.first_find or m.pending >= continuity.items.size() \
					or reserved.has(m.pending) or sites.mask[m.site] == Owner.LOCAL: return "reservation"
			reserved[m.pending] = true
		if m.resolved:
			if m.resolved < continuity.first_find or m.resolved >= continuity.items.size() \
					or resolved.has(m.resolved) or continuity.items[m.resolved] == null: return "allocation"
			resolved[m.resolved] = true
	if expected.spatial != sites.spatial or expected.occupied != sites.occupied or expected.city != sites.city \
			or expected.neighbourhoods != sites.neighbourhoods \
			or expected.humans != sites.humans or expected.seeking != sites.seeking \
			or expected.area != sites.area or expected.residents != sites.residents: return "census"
	if due.tickets != calendar.tickets or due.buckets != calendar.buckets or due.steps != calendar.steps:
		return "tickets"
	if rebuilt.groups.size() != cohorts.groups.size(): return "groups"
	for k in rebuilt.groups:
		if not cohorts.groups.has(k): return "group key"
		var g: Dictionary = cohorts.groups[k]
		if g.ranks != rebuilt.groups[k].ranks or g.budget != rebuilt.groups[k].budget \
				or g.pools[0].size() + g.pools[1].size() != g.ranks.size(): return "budget or pool"
		for i in 3:
			if g.history[i] < 0 or g.history[i] > continuity.history[i] - unbound[i]: return "history"
		unbound += g.history
	if unbound != continuity.history or continuity.committed + reserved.size() != continuity.items.size() - continuity.first_find \
			or continuity.committed + reserved.size() > unbound.z: return "outcomes"
	for uid in range(1, continuity.items.size()):
		var r = continuity.items[uid]
		if reserved.has(uid):
			if r != null: return "double claim"
			continue
		if r == null or r.item.uid != uid or r.holder < 0 or r.holder >= all.size(): return "UID"
		stock[r.holder] += Cohorts.stock_delta(r.item)
		kits[r.holder] += int(r.item.kind == "first_aid_kit")
	for id in range(1, all.size()):
		if stock[id] != all[id].stock or kits[id] != all[id].kits: return "stock"
	return ""
