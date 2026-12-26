extends RefCounted
## NPC-only secondary index over Simulation.actors. Only the simulation owner writes it.
## Actor zero stays in the ordered gameplay spatial index, outside the NPC census.

enum Owner { INDIVIDUAL }
enum State {
	SURVIVOR_INSIDE, SURVIVOR_OUTSIDE, ZOMBIE_INSIDE, ZOMBIE_OUTSIDE,
	DOWNED, DORMANT, REVIVIFYING
}
const COUNT_KEYS := ["survivors_inside", "survivors_outside", "zombies_inside",
	"zombies_outside", "downed", "dormant", "revivifying"]
const NO_GROUP := -1

class Member:
	var site := -1
	var state: State
	var inside: bool
	var seeking: bool
	# Suspending a turn never transfers ownership, even for dormant bodies.
	var owner := Owner.INDIVIDUAL
	var group_id := NO_GROUP

var _width: int
var _members: Array[Member] = []
# Sparse site -> exclusive state -> ordered actor IDs. Never persist bucket totals.
var _blocks: Dictionary[int, Dictionary] = {}


func rebuild(actors: Array, width: int) -> void:
	_width = width
	_blocks.clear()
	_members.clear()
	_members.resize(actors.size())
	for id in range(1, actors.size()):
		_members[id] = Member.new()
		refresh(actors[id])


static func classify(actor: Dictionary) -> State:
	if actor.dormant: return State.DORMANT
	if actor.down: return State.REVIVIFYING if actor.human else State.DOWNED
	if actor.human: return State.SURVIVOR_INSIDE if actor.inside else State.SURVIVOR_OUTSIDE
	return State.ZOMBIE_INSIDE if actor.inside else State.ZOMBIE_OUTSIDE


func refresh(actor: Dictionary) -> void:
	var id: int = actor.id
	if id == 0: return
	var member := _members[id]
	var site: int = actor.y * _width + actor.x
	var state := classify(actor)
	member.inside = actor.inside
	member.seeking = actor.wants_revive and not actor.down and not actor.human
	if member.site == site and member.state == state: return
	if member.site >= 0:
		var old := _blocks[member.site]
		var ids: Array = old[member.state]
		ids.erase(id)
		if ids.is_empty(): old.erase(member.state)
		if old.is_empty(): _blocks.erase(member.site)
	member.site = site
	member.state = state
	if not _blocks.has(site): _blocks[site] = {}
	var block := _blocks[site]
	if not block.has(state): block[state] = []
	var bucket: Array = block[state]
	bucket.insert(bucket.bsearch(id), id)


func membership(id: int) -> Dictionary:
	if id <= 0 or id >= _members.size(): return {}
	var m := _members[id]
	return {"id":id, "site":m.site, "inside":m.inside, "state":m.state,
		"seeking":m.seeking, "owner":m.owner, "group_id":m.group_id}


func ids_at(site: int, state: State) -> Array:
	if not _blocks.has(site) or not _blocks[site].has(state): return []
	return _blocks[site][state].duplicate()


## Stable encounter order across all compartments and life states.
func block_ids(site: int) -> Array[int]:
	var ids: Array[int] = []
	if _blocks.has(site):
		for bucket: Array in _blocks[site].values(): ids.append_array(bucket)
		ids.sort()
	return ids


## A seeker remains a standing zombie. Only the seven exclusive buckets sum to total.
func counts(site: int = -1) -> Dictionary:
	var result := {"total":0, "seeking":0}
	for key in COUNT_KEYS: result[key] = 0
	if site == -1:
		for key in _blocks: _add_block(result, _blocks[key])
	elif _blocks.has(site):
		_add_block(result, _blocks[site])
	return result


func _add_block(result: Dictionary, block: Dictionary) -> void:
	for state: int in block:
		var ids: Array = block[state]
		result[COUNT_KEYS[state]] += ids.size()
		result.total += ids.size()
		if state == State.ZOMBIE_INSIDE or state == State.ZOMBIE_OUTSIDE:
			for id in ids: result.seeking += int(_members[id].seeking)


## Explicit audit for tests and diagnostics, never a per-tick scan. Cross-check both
## directions and the separate ordered targeting index, including the player there.
func integrity_errors(actors: Array, size: Vector2i, spatial: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if actors.is_empty() or _members.size() != actors.size() or _width != size.x:
		errors.append("Roster size or map width changed")
		return errors
	var indexed := {}
	var occupied := {}
	var total := 0
	for site in _blocks:
		if site < 0 or site >= size.x * size.y or _blocks[site].is_empty():
			errors.append("Invalid population block %d" % site)
		for state in _blocks[site]:
			var ids: Array = _blocks[site][state]
			total += ids.size()
			if state not in State.values() or ids.is_empty():
				errors.append("Invalid population bucket at %d" % site)
			var previous := 0
			for id in ids:
				if id <= 0 or id >= actors.size() or id <= previous or indexed.has(id):
					errors.append("Invalid, unordered or duplicate ownership for actor %d" % id)
				indexed[id] = Vector2i(site, state)
				previous = id
	for site in spatial:
		if site < 0 or site >= size.x * size.y or spatial[site].is_empty():
			errors.append("Invalid spatial block %d" % site)
		var previous := -1
		for id in spatial[site]:
			if id < 0 or id >= actors.size() or id <= previous or occupied.has(id):
				errors.append("Invalid, unordered or duplicate spatial actor %d" % id)
			occupied[id] = site
			previous = id
	if total != actors.size() - 1 or indexed.size() != total or occupied.size() != actors.size():
		errors.append("Incorrect population total")
	for id in actors.size():
		if not actors[id] is Dictionary or actors[id].get("id") != id:
			errors.append("Missing or misplaced actor %d" % id)
			continue
		var a: Dictionary = actors[id]
		if not valid_location(a, size):
			errors.append("Invalid location for actor %d" % id)
			continue
		var site: int = a.y * size.x + a.x
		if occupied.get(id, -1) != site: errors.append("Stale spatial index for actor %d" % id)
		if id == 0: continue
		if a.dormant and (a.human or not a.down):
			errors.append("Invalid dormant state for NPC %d" % id)
		var m := _members[id]
		if m == null or m.owner != Owner.INDIVIDUAL or m.group_id != NO_GROUP:
			errors.append("Missing or conflicting owner for NPC %d" % id)
			continue
		var state := classify(a)
		if m.site != site or m.state != state or m.inside != a.inside or indexed.get(id) != Vector2i(site, state) \
				or m.seeking != (a.wants_revive and not a.down and not a.human):
			errors.append("Stale population index for NPC %d" % id)
	return errors


static func valid_location(a: Dictionary, size: Vector2i) -> bool:
	return typeof(a.get("x")) in [TYPE_INT, TYPE_FLOAT] and typeof(a.get("y")) in [TYPE_INT, TYPE_FLOAT] \
		and a.x >= 0 and a.x < size.x and a.y >= 0 and a.y < size.y and a.x == int(a.x) and a.y == int(a.y)
