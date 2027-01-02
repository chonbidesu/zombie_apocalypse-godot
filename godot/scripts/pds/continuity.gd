extends RefCounted
## PdsContinuity. Immutable generation inputs and historical observations are
## evidence. Only the UID index is spendable. No remote actor dictionaries.
const Cohorts = preload("res://scripts/pds/cohorts.gd")
const Registry = preload("res://scripts/population_registry.gd")
const Catalog = preload("res://scripts/catalog.gd")

var origins := []
var anchors := {}
var items := [null] # UID -> {holder, item}, null for a reserved synthetic find
var first_find := 1
var episode := 0
var history := Vector3i.ZERO
var committed := 0


func register(a: Dictionary) -> bool:
	if a.id != origins.size() or a.ap > Catalog.AP_CAP or a.xp < 0 or (a.id > 0 and a.ap < 0):
		return false
	var origin := {"id": a.id, "first": a.first, "last": a.last, "job": a.job,
		"sex": a.sex, "adjective": a.adjective, "original_human": a.original_human, "home": a.home,
		"prefers_undead": a.prefers_undead, "ap": a.ap, "xp": a.xp,
		"lab": "lab_experience" in a.human_skills, "construction": "construction" in a.human_skills}
	origin.make_read_only()
	origins.append(origin)
	for item in a.inventory:
		if item.uid <= 0 or item.uid >= first_find or items[item.uid] != null \
				or item.ammo < 0 or not Catalog.ITEMS.has(item.kind): return false
		items[item.uid] = {"holder": a.id, "item": item.duplicate(true)}
	return true


func matches(a: Dictionary, m: Dictionary, width: int) -> bool:
	# Called only for explicit local identification.
	var origin: Dictionary = origins[m.id]
	for key in ["id", "first", "last", "job", "adjective", "sex", "original_human", "prefers_undead"]:
		if a.get(key) != origin[key]: return false
	if a.y * width + a.x != m.site or a.inside != m.inside or a.hp != m.hp \
			or a.ap != origin.ap or a.xp != origin.xp or m.seeking != (a.wants_revive and not a.down and not a.human) \
			or Registry.classify(a) != m.state or a.inventory.size() != m.stock.x: return false
	var seen := {}
	for item in a.inventory:
		var uid: int = item.uid
		if uid <= 0 or uid >= items.size() or seen.has(uid) or items[uid] == null \
				or items[uid].holder != m.id or items[uid].item != item: return false
		seen[uid] = true
	return a.equipped == -1 or seen.has(a.equipped)


func identify(a: Dictionary, step: int) -> void:
	anchors[a.id] = {"identified": step, "frozen": step, "observed": a.duplicate(true)}


func freeze(id: int, step: int) -> void:
	# Local work after identification is already in the authoritative token
	# and UID index. Do not overwrite the player's historical observation.
	if anchors.has(id): anchors[id].frozen = step


func valid_anchor(id: int, start: int, now: int, size: Vector2i) -> bool:
	var a = anchors[id]
	if not a is Dictionary or a.size() != 3 or not a.get("identified") is int or not a.get("frozen") is int \
			or a.identified < start or a.frozen < a.identified or a.frozen > now: return false
	var fact = a.get("observed")
	if not fact is Dictionary or not Registry.valid_location(fact, size) \
			or not fact.get("inventory") is Array or not fact.get("equipped") is int \
			or not fact.get("human_skills") is Array or not fact.get("zombie_skills") is Array \
			or not fact.get("trust") is Dictionary: return false
	for key in ["id", "first", "last", "sex", "job", "adjective", "original_human", "prefers_undead"]:
		if not is_same(fact.get(key), origins[id][key]): return false
	for key in ["human", "down", "dormant", "inside", "wants_revive"]:
		if not fact.get(key) is bool: return false
	for key in ["hp", "ap", "xp", "ready_at"]:
		if not fact.get(key) is int or fact[key] < 0: return false
	if fact.ap > Catalog.AP_CAP or fact.hp > 60 or fact.down != (fact.hp == 0) \
			or (fact.dormant and (fact.human or not fact.down)): return false
	var seen := {}
	for item in fact.inventory:
		if not item is Dictionary or not item.get("uid") is int or item.uid <= 0 or item.uid >= items.size() \
				or seen.has(item.uid) or items[item.uid] == null or items[item.uid].item != item: return false
		seen[item.uid] = true
	return fact.equipped == -1 or seen.has(fact.equipped)


func summarize(g: Dictionary, delta: Vector3i, count: int, sequence: int) -> bool:
	# Synthetic inputs only. At most one kit per successful search.
	if sequence != episode + 1 or sequence > 0xffffffff or count < 0 or count > delta.z: return false
	for i in 3:
		if delta[i] < 0 or delta[i] > Cohorts.MAX_SUM - history[i]: return false
	episode = sequence
	history += delta
	g.history += delta
	g.budget.pending += count
	return true


func reserve(m: Dictionary) -> void:
	m.pending = items.size()
	items.append(null)


func resolve(m: Dictionary) -> int:
	# Last applicable allocation, not a claim that the item is still held.
	return m.pending if m.pending > 0 else m.resolved


func commit_once(m: Dictionary, g: Dictionary, uid: int, step: int) -> bool:
	if uid <= 0 or uid != m.pending or items[uid] != null or g.budget.pending <= 0: return false
	items[uid] = {"holder": m.id, "item": {"uid": uid, "kind": "first_aid_kit", "ammo": 0, "durability": 0}}
	m.stock.x += 1
	g.budget.stock.x += 1
	m.kits += 1
	g.budget.kits += 1
	g.budget.pending -= 1
	m.pending = 0
	m.resolved = uid
	m.cursor = step
	committed += 1
	return true
