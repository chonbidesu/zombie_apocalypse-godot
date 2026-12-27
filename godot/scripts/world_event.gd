extends RefCounted
## Persistent intent only. Members are ordered IDs, never actor copies. The
## lowest remaining ID anchors the location even when the group is spread out.

const C = preload("res://scripts/catalog.gd")
const MINUTE := C.CLOCK_STEPS_PER_MINUTE
const HORDE := "roaming_horde"
const CONVERGENCE := "call_convergence"
const SIEGE := "building_siege"
const MALL := "mall_siege"
const DISPERSE := "horde_dispersal"
const RECLAIM := "reclamation"
const SHELTER := "safehouse"
const LAB := "necrotech_restoration"
const REVIVE := "revive_point"
const MIGRATE := "evacuation"
const UNDEAD := [HORDE, CONVERGENCE, SIEGE, MALL, DISPERSE]
const SURVIVORS := [RECLAIM, SHELTER, LAB, REVIVE, MIGRATE]
const HISTORY_LIMIT := 16
const INTERVAL := 15 * MINUTE
const LIFETIME := 360 * MINUTE
const CALL_LIFETIME := 90 * MINUTE
const PHASES := ["travelling", "on_site", "detailed", "scattering"]

var id: int
var type: String
var participants: Array[int] = []
var location: int
var objective: int
var start_step: int
var next_step: int
var phase: String
var expires_step: int
var minimum: int
var history: Array = []


func record(step: int, reason: String, actor := 0) -> void:
	# Bounded chronological evidence, separate from the player's message feed.
	history.append([step, type, location, objective, reason, actor])
	if history.size() > HISTORY_LIMIT: history.pop_front()


func deadline() -> int:
	return start_step - start_step % MINUTE + (CALL_LIFETIME if type == CONVERGENCE else LIFETIME)


func data() -> Dictionary:
	return {"id":id, "type":type, "participants":participants.duplicate(),
		"location":location, "objective":objective, "start_step":start_step,
		"next_step":next_step, "phase":phase, "expires_step":expires_step,
		"minimum":minimum, "history":history.duplicate(true)}


static func standing(a: Dictionary, human: bool) -> bool:
	return a.id > 0 and a.human == human and not a.down and not a.get("dormant", false) \
		and (human or not a.get("wants_revive", false))


static func integer(n: Variant, low: int, high: int) -> bool:
	return typeof(n) in [TYPE_INT, TYPE_FLOAT] and n >= low and n <= high and n == int(n)


## Validate the complete record against the incoming city before replacing
## anything. JSON numbers must be normalized for typed IDs and seeded routes.
func decode(row: Variant, city: Dictionary, previous: int, sequence: int) -> bool:
	if not row is Dictionary or not integer(row.get("id"), previous + 1, sequence): return false
	if row.get("type") not in UNDEAD and row.get("type") not in SURVIVORS: return false
	if row.get("phase") not in PHASES: return false
	id = int(row.id)
	type = row.type
	phase = row.phase
	var step := int(city.clock_step)
	var last: int = city.blocks.size() - 1
	if not integer(row.get("location"), 0, last) or not integer(row.get("objective"), 0, last): return false
	location = int(row.location)
	objective = int(row.objective)
	if phase != "detailed" and (phase == "scattering") != (type == DISPERSE): return false
	if phase in ["travelling", "on_site"] and (phase == "on_site") != (location == objective): return false
	var kind: String = city.blocks[objective].type
	if type == MALL and kind != "mall" or type == LAB and kind != "necrotech_lab": return false
	if type in [SIEGE, SHELTER, RECLAIM] and kind not in C.BUILDINGS: return false
	if not integer(row.get("start_step"), 0, step): return false
	start_step = int(row.start_step)
	if row.get("expires_step") != deadline() or deadline() <= step: return false
	expires_step = int(row.expires_step)
	if not integer(row.get("next_step"), step + 1, mini(step + INTERVAL, expires_step)): return false
	next_step = int(row.next_step)
	if (expires_step - next_step) % INTERVAL != 0: return false
	minimum = 1 if type == CONVERGENCE else 2
	if row.get("minimum") != minimum or not row.get("participants") is Array: return false
	if row.participants.size() < minimum or row.participants.size() >= city.actors.size(): return false
	var prior := 0
	for member in row.participants:
		if not integer(member, prior + 1, city.actors.size() - 1): return false
		prior = int(member)
		var a: Dictionary = city.actors[prior]
		if not standing(a, type in SURVIVORS): return false
		if participants.is_empty() and location != a.y * city.width + a.x: return false
		participants.append(prior)
	if not row.get("history") is Array or row.history.is_empty() or row.history.size() > HISTORY_LIMIT: return false
	prior = start_step
	for item in row.history:
		if not item is Array or item.size() != 6 or not integer(item[0], prior, step): return false
		if item[1] not in UNDEAD and item[1] not in SURVIVORS: return false
		if not integer(item[2], 0, last) or not integer(item[3], 0, last): return false
		if not item[4] is String or item[4].is_empty() or item[4].length() > 48: return false
		if not integer(item[5], 0, city.actors.size() - 1): return false
		prior = int(item[0])
		history.append([prior, item[1], int(item[2]), int(item[3]), item[4], int(item[5])])
	return true
