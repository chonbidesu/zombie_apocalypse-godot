extends RefCounted
## PdsSites. One mask entry per real block, including empty and player-only
## sites. Spatial order includes the player. All other indexes are NPC-only.
enum Owner { LOCAL, BLOCK, NEIGHBOURHOOD }
const Registry = preload("res://scripts/population_registry.gd")
const S = Registry.State
const BINS := [0, 0, 0, 0, 0, 0, 0]

var mask := PackedByteArray()
var epochs := PackedInt64Array()
var changed := PackedInt64Array()
var area := [0, 0, 0]
var residents := [0, 0, 0]
var spatial := {}
var occupied := {}
var neighbourhoods := {} # secondary census of neighbourhood-owned slices only
var width: int
var city := BINS.duplicate()
var seeking := 0
var humans := 0
var bucket_ops := 0


func setup(dimensions: Vector2i, step: int, player_site: int, player_human: bool) -> void:
	width = dimensions.x
	var size := dimensions.x * dimensions.y
	mask.resize(size)
	mask.fill(Owner.NEIGHBOURHOOD)
	area[Owner.NEIGHBOURHOOD] = size
	epochs.resize(size)
	changed.resize(size)
	changed.fill(step)
	spatial[player_site] = [0]
	humans = int(player_human)


func _area_census(site: int, delta: int, seekers: int) -> Array:
	# Same 10x10 addresses as Simulation.neighbourhood_key, including edges.
	@warning_ignore("integer_division")
	var cell := Vector2i((site % width) / 10, site / width / 10)
	if not neighbourhoods.has(cell):
		neighbourhoods[cell] = {"total": 0, "bins": BINS.duplicate(), "seeking": 0}
	var c: Dictionary = neighbourhoods[cell]
	c.total += delta
	c.seeking += seekers
	if c.total == 0: neighbourhoods.erase(cell)
	return c.bins


func remap(site: int, desired: int, revision: int, step: int) -> void:
	var old := mask[site]
	var n: int = occupied[site].total if occupied.has(site) else 0
	area[old] -= 1
	area[desired] += 1
	residents[old] -= n
	residents[desired] += n
	var sign_change := int(desired == Owner.NEIGHBOURHOOD) - int(old == Owner.NEIGHBOURHOOD)
	if n > 0 and sign_change != 0:
		var c: Dictionary = occupied[site]
		var bins := _area_census(site, sign_change * n, sign_change * c.seeking)
		for i in BINS.size(): bins[i] += sign_change * c.bins[i]
	mask[site] = desired
	epochs[site] = revision
	changed[site] = step


func contains(m: Dictionary) -> bool:
	var ids: Array = spatial.get(m.site, [])
	var slot := ids.bsearch(m.id)
	return slot < ids.size() and ids[slot] == m.id


func index(m: Dictionary, delta: int) -> void:
	var site: int = m.site
	if delta > 0:
		if not spatial.has(site): spatial[site] = []
		if not occupied.has(site):
			occupied[site] = {"bins": BINS.duplicate(), "inside": 0, "seeking": 0, "total": 0}
	var ids: Array = spatial[site]
	var slot := ids.bsearch(m.id)
	if delta > 0:
		ids.insert(slot, m.id)
	else:
		ids.remove_at(slot)
		if ids.is_empty(): spatial.erase(site)
	var c: Dictionary = occupied[site]
	c.total += delta
	c.bins[m.state] += delta
	c.inside += int(m.inside) * delta
	c.seeking += int(m.seeking) * delta
	if c.total == 0: occupied.erase(site)
	city[m.state] += delta
	if mask[site] == Owner.NEIGHBOURHOOD:
		var bins := _area_census(site, delta, int(m.seeking) * delta)
		bins[m.state] += delta
	residents[mask[site]] += delta
	seeking += int(m.seeking) * delta
	if m.state in [S.SURVIVOR_INSIDE, S.SURVIVOR_OUTSIDE, S.REVIVIFYING]: humans += delta
	bucket_ops += 1
