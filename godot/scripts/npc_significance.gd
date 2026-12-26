extends RefCounted
## Sticky evidence on the original NPC records. No names, items or AI decisions
## depend on these flags. A relationship can outlive the link that established it.

const PLAYER := 1
const TRUST := 2
const TRANSFER := 4
const COMBAT := 8
const RELATIONSHIP := 16
const ALL := PLAYER | TRUST | TRANSFER | COMBAT | RELATIONSHIP


static func record(a: Dictionary, b: Dictionary, reasons: int) -> void:
	if a.id == b.id: return
	if a.id == 0 or b.id == 0: reasons |= PLAYER
	if a.id > 0: a.significance |= reasons
	if b.id > 0: b.significance |= reasons


static func valid(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= 0 and value <= ALL and value == int(value)


## v1-v3 have no durable interaction ledger. Recover only identifiable evidence,
## before transient links expire. Never match names or parse localized prose.
static func migrate(actors: Array, messages: Array) -> void:
	for a: Dictionary in actors:
		if a.id > 0:
			if a.hostile_to_player_until > 0: a.significance |= PLAYER | COMBAT
			if a.next_survivor_reaction_step > 0: a.significance |= PLAYER
			if a.last_action in ["attack", "bite"]: a.significance |= COMBAT
			if a.last_action == "give": a.significance |= TRANSFER
		for key in a.trust:
			if str(key).is_valid_int(): _link(actors, a, int(key), TRUST)
		for key in a.request_after:
			if str(key).is_valid_int(): _link(actors, a, int(key), RELATIONSHIP)
		_link(actors, a, a.grasp_target, COMBAT | RELATIONSHIP)
		_link(actors, a, a.grasped_by, COMBAT | RELATIONSHIP)
		_link(actors, a, a.trail_from, RELATIONSHIP)
	for event: Dictionary in messages:
		var id: int = event.actor
		if id > 0 and id < actors.size():
			if event.action in ["attack", "bite"]: actors[id].significance |= COMBAT
			if event.action == "give": actors[id].significance |= TRANSFER
			if event.action == "speech": actors[id].significance |= PLAYER
		if id == 0 and event.get("dna_report") is Dictionary:
			_link(actors, actors[0], int(event.dna_report.get("target", -1)), PLAYER)


static func _link(actors: Array, a: Dictionary, id: int, reasons: int) -> void:
	if id >= 0 and id < actors.size(): record(a, actors[id], reasons)
