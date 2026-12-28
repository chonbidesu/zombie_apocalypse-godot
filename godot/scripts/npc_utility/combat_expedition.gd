extends RefCounted
## A short ground trip from an observed, intact shelter. Never follow a
## roster ID to its new position. All commands run on the simulation owner.
const AI = preload("res://scripts/npc_ai.gd")
const C = preload("res://scripts/catalog.gd")
const Field = preload("res://scripts/npc_utility/field_work.gd")
const START_HP := 40
const RETREAT_HP := 35


static func active(a: Dictionary) -> bool:
	return a.has("ap_session") and a.ap_session.primary == "sortie"


# Look at streets only, including the shelter doorstep. A second standing
# zombie anywhere in sight vetoes the outing, irrespective of private intent.
static func _isolated(s, a: Dictionary) -> Dictionary:
	var lone: Dictionary = {}
	for site in s.npc_local_sites(a):
		for id in s.spatial.get(site.id, []):
			var z: Dictionary = s.actors[id]
			if z.inside or z.human or z.down or z.dormant: continue
			if not lone.is_empty() or site.revive_point or site.id in a.get("npc_known_markers", []): return {}
			lone = z
	return lone


# After urgent work, prepare for the street without assuming a target's
# armour, remaining HP or skills. Never spend a whole clip on a partial mag.
static func quiet(s, a: Dictionary, here: Dictionary) -> bool:
	if not a.inside or a.infected or a.hp <= RETREAT_HP or a.ap <= Field.RESERVE or here.ruin != 0: return false
	if a.supply_goal >= 0 or a.has("ap_session"): return false
	var best := AI.best_weapon(s, a, {})
	if not best.is_empty():
		if a.equipped != best.uid: return s._try(a, "equip", -1, {"uid":best.uid})
		var def: Dictionary = C.ITEMS[best.kind]
		if def.has("capacity") and best.ammo + def.reload_amount <= def.capacity and s._try(a, "reload"): return true
	var effective := AI.expedition_weapon(s, a, best)
	if effective and a.hp >= START_HP and here.barricade <= 4 and here.fort.is_empty() and s.sessions.can_depart():
		var z := _isolated(s, a)
		if not z.is_empty() and _depart(s, a, here, z): return true
	return s.npc_planner.supplies.combat_trip(s, a, here, best, effective)


static func _depart(s, a: Dictionary, here: Dictionary, z: Dictionary) -> bool:
	var site: Dictionary = s.current_block(z)
	if not site.fort.is_empty() or (a.avoid_site == site.id and a.avoid_until > s.minute): return false
	var street := a.duplicate()
	street.inside = false
	var walk: int = 0 if site.id == here.id else s.cost(street, "move")
	var out: int = s.cost(a, "leave") + walk
	var back: int = walk + s.cost(street, "enter")
	var price: int = s.cost(street, "attack")
	if not s.ApSessions.funded(a, price, out, back, Field.RESERVE): return false
	s.sessions.plan(s, a, "sortie", site.id, "attack", here.id, price, out, back, Field.RESERVE, z.id)
	if s._try(a, "leave"): return true
	s.sessions.finish(a)
	return false


static func _step(s, a: Dictionary, site: Dictionary) -> bool:
	var step := {"dx":site.x - a.x, "dy":site.y - a.y, "free_run":false}
	if not s._try(a, "move", -1, step): return false
	a.route.clear()
	return true


static func resume(s, a: Dictionary, here: Dictionary) -> bool:
	var job: Dictionary = a.ap_session
	if a.inside:
		s.sessions.finish(a)
		return false
	var shelter: Dictionary = s.blocks[job.safe_site]
	var site: Dictionary = s.blocks[job.goal]
	var accessible: bool = s.npc_site_visible(a, shelter) and shelter.ruin == 0 and shelter.barricade <= 4
	var back: int = s.cost(a, "enter")
	var walk: int = s.cost(a, "move") if site.id != here.id else 0
	if site.id != shelter.id: back += s.cost(a, "move")
	var price: int = s.cost(a, "attack")
	# A collective invitation is a chance to act, not AP. Reserve both the
	# commands and their costs for getting back through the door.
	var turns: int = int(walk > 0) + 1 + int(site.id != shelter.id)
	if accessible and job.secondary == "attack" and job.strikes < s.ApSessions.MAX_STRIKES \
			and a.hp > RETREAT_HP and not a.infected and (s.npc_in_detail(a) or job.remaining >= turns) \
			and s.ApSessions.funded(a, price, walk, back, Field.RESERVE) and AI.expedition_weapon(s, a, s.weapon_for_action(a)):
		var z := _isolated(s, a)
		if not z.is_empty() and z.id == job.target and s.current_block(z).id == site.id:
			s.sessions.plan(s, a, "sortie", site.id, "attack", shelter.id, price, walk, back, Field.RESERVE, z.id)
			if walk > 0:
				if _step(s, a, site): return true
			elif s._try(a, "attack", z.id): return true
		# Do not immediately repeat a failed lead after reaching shelter.
		a.avoid_site = site.id
		a.avoid_until = s.minute + 60
	# Commit to withdrawal even if another target appears on the way back.
	job.secondary = "return"
	if accessible:
		if here.id == shelter.id:
			if s._try(a, "enter"): return true
		elif Field.street_danger(s, shelter) == 0 and _step(s, a, shelter): return true
	return Field.withdraw(s, a, here)
