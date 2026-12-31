extends RefCounted
## A short ground trip from an observed, intact shelter. Never follow a
## roster ID to its new position. All commands run on the simulation owner.
const AI = preload("res://scripts/npc_ai.gd")
const C = preload("res://scripts/catalog.gd")
const Field = preload("res://scripts/npc_utility/field_work.gd")
const Aid = preload("res://scripts/npc_utility/first_aid.gd")
const Pref = preload("res://scripts/npc_utility/preferences.gd")
const START_HP := 40
const RETREAT_HP := 35


static func active(a: Dictionary) -> bool:
	return a.has("ap_session") and a.ap_session.primary == "sortie"


static func marked(a: Dictionary, site: Dictionary) -> bool:
	return site.revive_point or site.id in a.get("npc_known_markers", [])


static func care(s, a: Dictionary, here: Dictionary, people: Array) -> bool:
	if Aid.local(s, a, here, people): return true
	if a.inside or a.has("ap_session") or a.has("field_site") or a.hp < START_HP or a.infected: return false
	if not Aid.spare_for_xp(s, a) or not Aid.visible_patient(s, a).is_empty(): return false
	# An already exposed worker can treat a wound without attacking. Check
	# the available action in reach, never a remote zombie's HP.
	var z := _isolated(s, a)
	if z.is_empty() or not s.nearby(a, z) or not s.reason(a, "heal", z.id).is_empty(): return false
	if not Field.budget(s, a, here, "heal", z.id, true): return false
	if s._try(a, "heal", z.id): return true
	s.sessions.finish(a)
	return false


# Keep fights off service queues. A lone opponent on the doorstep can
# still be engaged from cover when a different street is occupied.
static func _isolated(s, a: Dictionary) -> Dictionary:
	var lone: Dictionary = {}
	var home: int = a.ap_session.safe_site if active(a) else s.current_block(a).id
	var doorstep: Dictionary = {}
	var count := 0
	var meeting := -2
	for site in s.npc_local_sites(a):
		for id in s.spatial.get(site.id, []):
			var z: Dictionary = s.actors[id]
			if z.inside or z.human or z.down or z.dormant: continue
			if meeting == -2: meeting = s.Revival.meeting(s,a)
			if marked(a,site) or s.dna_human_training(z) or site.id == meeting:
				if site.id == home: return {}
				continue
			count += 1
			if site.id == home:
				if not doorstep.is_empty(): return {}
				doorstep = z
			lone = z
	return lone if count <= 1 else doorstep


# After urgent work, prepare for the street without assuming a target's
# armour, remaining HP or skills. Never spend a whole clip on a partial mag.
static func quiet(s, a: Dictionary, here: Dictionary) -> bool:
	if not a.inside or a.infected or a.hp <= RETREAT_HP or a.ap <= Field.RESERVE or here.ruin != 0: return false
	if a.supply_goal >= 0 or a.has("ap_session"): return false
	var ready: bool = a.hp >= START_HP and here.barricade <= 4 and here.fort.is_empty() and s.sessions.can_depart()
	var provider: bool = Aid.trained(a) and not s.item_kind(a, Aid.KIT).is_empty()
	if ready and provider:
		var patient := Aid.visible_patient(s, a)
		if not patient.is_empty():
			if _clear_streets(s, a) and _depart(s, a, here, patient, "aid"): return true
			# Don't spend the stock on an XP outing while a patient needs it.
			ready = false
	var best := AI.best_weapon(s, a, {})
	if s.has_skill(a,"axe_proficiency") and s.item_kind(a,"fire_axe").is_empty() and s.search_tables.get(here.type,{}).has("fire_axe"):
		if s.npc_planner.supplies.combat_trip(s,a,here,best,false): return true
	if not best.is_empty():
		if a.equipped != best.uid: return s._try(a, "equip", -1, {"uid":best.uid})
		var def: Dictionary = C.ITEMS[best.kind]
		if def.has("capacity") and best.ammo + def.reload_amount <= def.capacity and s._try(a, "reload"): return true
	var effective := AI.expedition_weapon(s, a, best)
	# Behind a holding wall, let the strongest weapons take the risk.
	if effective and here.barricade and not _worth_exposing(s,a,best): ready = false
	if effective and ready and a.hp >= START_HP + 3 - Pref.level(s, a, Pref.Trait.RISK):
		var z := _isolated(s, a)
		if not z.is_empty():
			var phase := "attack"
			if s.whack_n_fak and Aid.spare_for_xp(s, a) and (provider or Aid.visible_patient(s, a).is_empty()):
				# Reluctant clinicians want a second spare before planning
				# a strike. A committed follow-up still honours the original plan.
				if Pref.level(s, a, Pref.Trait.WHACK) > 0 or Aid.kits(a) >= 3: phase = "whack"
			if _depart(s, a, here, z, phase): return true
	return s.npc_planner.supplies.combat_trip(s, a, here, best, effective)


static func _worth_exposing(s, a: Dictionary, weapon: Dictionary) -> bool:
	var stats: Dictionary = s.attack_stats(a, {}, "attack", weapon)
	return stats.hit * stats.damage >= 70.0


static func _clear_streets(s, a: Dictionary) -> bool:
	for site in s.npc_local_sites(a):
		for id in s.spatial.get(site.id, []):
			var t: Dictionary = s.actors[id]
			if not t.inside and not t.human and not t.down and not t.dormant: return false
	return true


static func _price(s, street: Dictionary, phase: String) -> int:
	if phase == "whack": return s.cost(street, "attack") + s.cost(street, "heal")
	return s.cost(street, "attack" if phase == "attack" else "heal")


static func _depart(s, a: Dictionary, here: Dictionary, target: Dictionary, phase: String) -> bool:
	var site: Dictionary = s.current_block(target)
	if not site.fort.is_empty() or (a.avoid_site == site.id and a.avoid_until > s.minute): return false
	var street := a.duplicate()
	street.inside = false
	var walk: int = 0 if site.id == here.id else s.cost(street, "move")
	var out: int = s.cost(a, "leave") + walk
	var back: int = walk + s.cost(street, "enter")
	var price := _price(s, street, phase)
	var margin := Field.RESERVE if phase == "aid" else Pref.reserve(s, a, Field.RESERVE)
	if not s.ApSessions.funded(a, price, out, back, margin): return false
	s.sessions.plan(s, a, "sortie", site.id, phase, here.id, price, out, back, margin, target.id)
	if s._try(a, "leave"): return true
	s.sessions.finish(a)
	return false


static func _step(s, a: Dictionary, site: Dictionary) -> bool:
	var step := {"dx":site.x - a.x, "dy":site.y - a.y, "free_run":false}
	if not s._try(a, "move", -1, step): return false
	a.route.clear()
	return true


static func _work(s, a: Dictionary, site: Dictionary, walk: int) -> bool:
	var job: Dictionary = a.ap_session
	if job.secondary == "aid":
		if not _clear_streets(s, a) or s.item_kind(a, Aid.KIT).is_empty(): return false
		var patient := Aid.patient(s, a, s.occupants(site, false))
		if patient.is_empty() or patient.id != job.target: return false
		return _step(s, a, site) if walk else s._try(a, "heal", patient.id)
	var z := _isolated(s, a)
	if z.is_empty() or z.id != job.target or s.current_block(z).id != site.id: return false
	if job.secondary != "attack":
		if not s.whack_n_fak or not Aid.spare_for_xp(s, a) or not Aid.visible_patient(s, a).is_empty(): return false
		if job.secondary == "fak":
			return walk == 0 and s.reason(a, "heal", z.id).is_empty() and s._try(a, "heal", z.id)
	if not AI.expedition_weapon(s, a, s.weapon_for_action(a)): return false
	if walk: return _step(s, a, site)
	if job.secondary == "attack": return s._try(a, "attack", z.id)
	# Observe the actual hit. A miss, a kill or a lost opportunity ends this
	# attempt. No second attack, even after a reload or ownership change.
	var hp: int = z.hp
	if not s._try(a, "attack", z.id): return false
	job.secondary = "fak" if not z.down and z.hp < hp else "return"
	job.action_ap = s.cost(a, "heal") if job.secondary == "fak" else 0
	a.avoid_site = site.id
	a.avoid_until = s.minute + 60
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
	var price := _price(s, a, job.secondary)
	# A collective invitation is a chance to act, not AP. Reserve both the
	# commands and their costs for getting back through the door.
	var turns: int = int(walk > 0) + 1 + int(site.id != shelter.id) + int(job.secondary == "whack")
	var margin := maxi(Field.RESERVE, job.emergency_ap)
	if accessible and job.secondary != "return" and job.strikes < Pref.strikes(s, a) \
			and a.hp > RETREAT_HP and not a.infected and (s.npc_in_detail(a) or job.remaining >= turns) \
			and s.npc_site_visible(a, site) and s.ApSessions.funded(a, price, walk, back, margin):
		s.sessions.plan(s, a, "sortie", site.id, job.secondary, shelter.id, price, walk, back, margin, job.target)
		if _work(s, a, site, walk): return true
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
