extends RefCounted
## PdsCodec. Internal fixture checkpoints only, relative to a generated
## world. Binary Variants preserve integer precision and packed arrays. No
## object decoding, ordinary saves, disk access or mutation of the source.
const Ledger = preload("res://scripts/pds/ledger.gd")
const Random = preload("res://scripts/pds/random.gd")
const FORMAT := "PDS-ledger-1"


static func _digest(data: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish()


static func pack_checkpoint(data: Dictionary) -> PackedByteArray:
	var bytes := var_to_bytes(data)
	return _digest(bytes) + bytes


static func encode_ledger(l: Ledger) -> PackedByteArray:
	var members := l.checkpoint_members()
	if members.is_empty(): return PackedByteArray()
	var c := l.continuity
	var summaries := {}
	var keys := l.cohorts.groups.keys()
	keys.sort()
	for k in keys:
		var value: Vector3i = l.cohorts.groups[k].history
		if value != Vector3i.ZERO: summaries[k] = value
	# Slot order never enters a draw. Rebuild derived indexes by ascending ID.
	return pack_checkpoint({"format": FORMAT, "random": Random.VERSION, "seed": l.cohorts.world,
		"size": l.size, "start": l.start, "now": l.now, "revision": l.revision,
		"player_site": l.player_site, "player_human": l.player_human,
		"mask": l.sites.mask, "epochs": l.sites.epochs, "changed": l.sites.changed,
		"members": members, "origins": c.origins, "anchors": c.anchors, "items": c.items,
		"first_find": c.first_find, "episode": c.episode, "committed": c.committed,
		"history": c.history, "summaries": summaries})


static func decode_ledger(bytes: PackedByteArray, source: Ledger) -> Ledger:
	if not source.allow_full_pass or bytes.size() <= 32: return null
	var body := bytes.slice(32)
	if _digest(body) != bytes.slice(0, 32): return null
	var d = bytes_to_var(body)
	if not d is Dictionary or d.size() != 21 or not is_same(d.get("format"), FORMAT): return null
	for key in ["seed", "random", "start", "now", "revision", "player_site", "first_find", "episode", "committed"]:
		if not d.get(key) is int: return null
	if d.random != Random.VERSION or d.seed != source.cohorts.world or not is_same(d.get("size"), source.size) \
			or d.start != source.start or d.now < d.start or d.now >= Ledger.MAX_STEP \
			or d.revision < 0 or d.revision >= Ledger.MAX_STEP or d.player_site != source.player_site \
			or not is_same(d.get("player_human"), source.player_human) or d.first_find != source.continuity.first_find \
			or not d.get("origins") is Array or d.origins != source.continuity.origins \
			or not d.get("members") is Array or d.members.size() != source.population() + 1 \
			or not d.members[0] is Dictionary or not d.members[0].is_empty() or not d.get("summaries") is Dictionary: return null
	var n := source.size.x * source.size.y
	if not d.get("mask") is PackedByteArray or not d.get("epochs") is PackedInt64Array \
			or not d.get("changed") is PackedInt64Array or d.mask.size() != n \
			or d.epochs.size() != n or d.changed.size() != n: return null
	var l := Ledger.new()
	l.size = d.size
	l.start = d.start
	l.now = d.now
	l.revision = d.revision
	l.player_site = d.player_site
	l.player_human = d.player_human
	l.cohorts.world = d.seed
	l.sites.setup(l.size, l.start, l.player_site, l.player_human)
	for site in n:
		if d.mask[site] not in Ledger.Owner.values() or d.epochs[site] < 0 or d.epochs[site] > l.revision \
				or (d.epochs[site] == 0 and (d.mask[site] != Ledger.Owner.NEIGHBOURHOOD or d.changed[site] != l.start)) \
				or d.changed[site] < l.start or d.changed[site] > l.now: return null
		l.sites.remap(site, d.mask[site], d.epochs[site], d.changed[site])
	if not _restore_evidence(d, l, source): return null
	for id in range(1, d.members.size()):
		var m = d.members[id]
		if not m is Dictionary or not l.valid_member(m, id): return null
		l._restore_member(m)
	for k in d.summaries:
		if not k is int or not l.cohorts.groups.has(k) or not d.summaries[k] is Vector3i: return null
		l.cohorts.groups[k].history = d.summaries[k]
	l.allow_full_pass = true
	var error := l.audit()
	l.allow_full_pass = false
	return l if error.is_empty() else null


static func _restore_evidence(d: Dictionary, l: Ledger, source: Ledger) -> bool:
	if not d.get("items") is Array or d.items.size() < d.first_find or d.items[0] != null \
			or not d.get("history") is Vector3i or not d.get("anchors") is Dictionary \
			or d.episode < 0 or d.episode > 0xffffffff or d.committed < 0: return false
	for i in 3:
		if d.history[i] < 0 or d.history[i] > Ledger.Cohorts.MAX_SUM: return false
	var c := l.continuity
	c.origins = source.continuity.origins.duplicate()
	c.first_find = d.first_find
	c.items = d.items
	c.episode = d.episode
	c.history = d.history
	c.committed = d.committed
	for uid in range(1, c.items.size()):
		var r = c.items[uid]
		if r == null and uid >= c.first_find: continue
		if not r is Dictionary or r.size() != 2 or not r.get("holder") is int or not r.get("item") is Dictionary:
			return false
		if uid < c.first_find:
			var original: Dictionary = source.continuity.items[uid]
			if r.item != original.item or (r.holder == 0) != (original.holder == 0): return false
		elif r.holder == 0 or r.item != {"uid": uid, "kind": "first_aid_kit", "ammo": 0, "durability": 0}:
			return false
	c.anchors = d.anchors
	return true
