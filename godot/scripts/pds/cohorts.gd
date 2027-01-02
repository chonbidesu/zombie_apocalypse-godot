extends RefCounted
## PdsCohorts. Physical groups survive tier changes. Two swap-delete pools
## (unseen, anchored) share an ordered rank index, independent of slot order.
const Random = preload("res://scripts/pds/random.gd")
const Registry = preload("res://scripts/population_registry.gd")
const MAX_SUM := 1000000000
var world: int
var groups := {}
var slots := {} # id -> [group, pool, slot]
var bucket_ops := 0
var probes := 0
var created := 0
var removed := 0


static func key(m: Dictionary) -> int:
	return (m.site << 4) | (m.state << 1) | int(m.inside)


static func empty_budget() -> Dictionary:
	return {"ap": {}, "xp": {}, "hp": {}, "stock": Vector4i.ZERO,
		"technicians": 0, "builders": 0, "kits": 0, "pending": 0}


static func _bin(histogram: Dictionary, value: int, delta: int) -> void:
	var count: int = histogram.get(value, 0) + delta
	if count == 0: histogram.erase(value)
	else: histogram[value] = count


# Frozen opening contributions, never a tick or per-person debit. Only exact
# UID exceptions change the fixed-size (items, ammo, doses, tools) vector.
static func stock_delta(item: Dictionary) -> Vector4i:
	return Vector4i(1, item.ammo, int(item.kind == "syringe"), int(item.kind == "toolbox"))


static func supplies(b: Dictionary, m: Dictionary, origin: Dictionary, delta: int) -> void:
	b.stock += m.stock * delta
	b.kits += m.kits * delta
	if m.state > Registry.State.SURVIVOR_OUTSIDE: return
	if origin.lab and m.stock.z > 0: b.technicians += delta
	if origin.construction and m.stock.w > 0: b.builders += delta


func _budget(g: Dictionary, m: Dictionary, origin: Dictionary, delta: int) -> void:
	_bin(g.budget.ap, origin.ap, delta)
	_bin(g.budget.xp, origin.xp, delta)
	_bin(g.budget.hp, m.hp, delta)
	supplies(g.budget, m, origin, delta)
	g.budget.pending += int(m.pending > 0) * delta


func indexed(m: Dictionary, anchored: bool) -> bool:
	var k := key(m)
	var slot: Array = slots.get(m.id, [])
	if slot.size() != 3 or slot[0] != k or slot[1] != int(anchored) or not groups.has(k): return false
	var pool: Array = groups[k].pools[slot[1]]
	return slot[2] >= 0 and slot[2] < pool.size() and pool[slot[2]] == m.id


func _insert(g: Dictionary, id: int, pool: int) -> void:
	var ids: Array = g.pools[pool]
	slots[id] = [g.key, pool, ids.size()]
	ids.append(id)
	bucket_ops += 1


func _erase(g: Dictionary, id: int) -> void:
	var slot: Array = slots[id]
	var ids: Array = g.pools[slot[1]]
	var tail: int = ids.pop_back()
	if tail != id:
		ids[slot[2]] = tail
		slots[tail][2] = slot[2]
	slots.erase(id)
	bucket_ops += 1


func identify(m: Dictionary) -> void:
	var g: Dictionary = groups[key(m)]
	_erase(g, m.id)
	_insert(g, m.id, 1)


func merge(m: Dictionary, origin: Dictionary, anchored: bool, history: Vector3i) -> void:
	var k := key(m)
	if not groups.has(k):
		groups[k] = {"key": k, "pools": [[], []], "ranks": [], "budget": empty_budget(),
			"history": Vector3i.ZERO}
		created += 1
	var g: Dictionary = groups[k]
	_insert(g, m.id, int(anchored))
	var rank := Random.rank(world, k, m.id)
	g.ranks.insert(g.ranks.bsearch(rank), rank)
	_budget(g, m, origin, 1)
	g.history += history


func split(m: Dictionary, origin: Dictionary, step: int) -> Vector3i:
	var k := key(m)
	var g: Dictionary = groups[k]
	var n: int = g.ranks.size()
	var part: Vector3i = g.history
	# Bounded unbound exposure, work and search summaries. Named claims
	# always travel with the token, never through proportional rounding.
	if n > 1 and part != Vector3i.ZERO:
		for i in 3:
			var roll := Random.draw(world, step, k, 0, Random.Purpose.SHARE, m.id * 3 + i)
			part[i] = Random.share(part[i], 1, n, roll)
	g.history -= part
	_budget(g, m, origin, -1)
	_erase(g, m.id)
	g.ranks.remove_at(g.ranks.bsearch(Random.rank(world, k, m.id)))
	if n == 1:
		groups.erase(k)
		removed += 1
	return part


func reserve_capacity(k: int, count: int, step: int, episode: int) -> Array:
	if count <= 0 or not groups.has(k): return []
	var ranks: Array = groups[k].ranks
	if count > ranks.size(): return []
	# A seeded rotation over a canonical random permutation. O(count), no
	# sort or full pool scan on a small withdrawal. No RNG state on reads.
	var start := Random.draw(world, step, k, 0, Random.Purpose.START, episode) % ranks.size()
	var ids := []
	for i in count:
		ids.append(ranks[(start + i) % ranks.size()] & 0xffff)
	probes += count
	return ids
