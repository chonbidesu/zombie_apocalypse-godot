extends RefCounted
## Owner-side decisions after essential care. Collective pools hold live
## references, so a volunteer may already have left or fallen this round.
const AI = preload("res://scripts/npc_ai.gd")
const C = preload("res://scripts/catalog.gd")
const Aid = preload("res://scripts/npc_utility/first_aid.gd")
const Field = preload("res://scripts/npc_utility/field_work.gd")
const Pref = preload("res://scripts/npc_utility/preferences.gd")
const PEERS := 8
const STOCK := ["first_aid_kit", "syringe", "dna_extractor", "toolbox", "pistol_clip", "shotgun_shell", "fuel_can", "portable_generator", "fire_axe"]


static func turn(s, a: Dictionary, here: Dictionary, people: Array) -> bool:
	var tired: bool = s.npc_full_recovery and a.ap <= Field.RESERVE
	if a.infected and not people.any(func(t): return not t.human and not t.down and not t.wants_revive):
		if s.npc_planner.supplies.seek_cure(s,a,here): return true
	if not a.inside:
		# A returning worker should break contact before a chance encounter
		# turns into an unfunded duel. Deliberate outings have their own budget.
		var threats := Field.street_danger(s, here, true)
		if threats == 0: return false
		# A healthy fighter can still cover a colleague or earn XP against
		# one opponent with a funded way back. Re-evaluate after each action.
		if threats == 1 and a.ap > 12 and a.hp >= 40 and not a.infected \
				and AI.expedition_weapon(s, a, s.weapon_for_action(a)) and Field.budget(s, a, here, "attack"):
			return false
		if a.infected and s._try(a, "heal", a.id): return true
		if AI.retreat(s, a, true): return true
		return Field.withdraw(s, a, here)
	if not tired and (people.size() < 2 or a.infected or a.hp <= 22 or a.supply_goal >= 0 or a.has("ap_session")): return false
	var company := false
	for t in people:
		if t.id == a.id or t.down or not s.nearby(a, t): continue
		if not t.human:
			# Spend the return reserve before committing to full recovery
			# in contact, even when no intact entrance is visible here.
			if not tired: return false
			if not t.wants_revive: return Field.escape_room(s, a, here)
			continue
		company = true
	if tired:
		# Recovery can last most of a day. Prefer a real wall or a known
		# gathering place to sleeping alone behind a bare door.
		if not company and not here.barricade and a.ap >= 3:
			var refuge := AI.local_refuge(s, a, here)
			if not refuge.is_empty() and refuge.barricade and AI.relocate(s, a, here, refuge): return true
		# Already at the overnight stop. Keep enough for an emergency
		# exit and entry, and leave ground access open for other workers.
		if not a.infected and not here.ruin and s.barricade_strength(here) < C.BARRICADE_MAX_STRENGTH[4] \
				and s.has_skill(a, "construction") and a.ap >= 3 + s.cost(a, "barricade") \
				and s._try(a, "barricade"): return true
		if s.has_doors(here) and not s.doors_closed(here): return s._try(a, "close")
		return false
	if not company or here.ruin or Field.street_danger(s, here, true) > 0: return false
	return share(s, a, people)


## Only at a quiet stop, after care and defence. Never strand a worker
## mid-trip or alter the clock, refill target or low-AP escape threshold.
static func ready_to_rest(s, a: Dictionary, here: Dictionary) -> bool:
	if not s.npc_full_recovery or a.ap > 14 or not a.inside or here.ruin or not here.barricade: return false
	if a.infected or a.supply_goal >= 0 or a.has("ap_session") or a.has("field_site"): return false
	if s.world_events.event_for(a.id) != null or Field.street_danger(s, here, true): return false
	return C.AP_CAP - a.ap >= Pref.session_size(s, a)


static func share(s, a: Dictionary, people: Array) -> bool:
	if not s.ApSessions.funded(a, s.cost(a, "give"), 0, 0, Field.RESERVE): return false
	var offers := {}
	for item in a.inventory:
		if item.kind not in STOCK or offers.has(item.kind): continue
		if item.kind == Aid.KIT and Aid.kits(a) < 2: continue
		if s.npc_can_spare(a, item): offers[item.kind] = item.uid
	if offers.is_empty(): return false
	var priority := -1
	var target := -1
	var uid := -1
	for offset in mini(PEERS, people.size()):
		var t: Dictionary = people[(s.minute + a.id + offset) % people.size()]
		if t.id == a.id or t.id == 0 or not t.human or t.down or t.dormant or not s.nearby(a, t): continue
		if offers.has(Aid.KIT) and Aid.needs_help(s, a, t, s.has_skill(a, "diagnosis")):
			return s._try(a, "heal", t.id)
		if not s.acquisition_reason(t).is_empty(): continue
		for kind in offers:
			if not s.supply_needed_by(t, kind): continue
			if not s.item_kind(t, kind).is_empty():
				# A generous donor can equip a provider for a second patient.
				# Keep two so the same kit cannot be offered straight back.
				if kind != Aid.KIT or not Aid.trained(t) or Aid.kits(t) != 1 or Aid.kits(a) < 3 \
						or Pref.level(s, a, Pref.Trait.CARE) < 2: continue
				if priority < 0:
					priority = 0
					target = t.id
					uid = offers[kind]
				continue
			var value := 3 if t.supply_kind == kind else (2 if kind in [Aid.KIT, "syringe", "toolbox"] else 1)
			if value > priority:
				priority = value
				target = t.id
				uid = offers[kind]
	return target >= 0 and s._try(a, "give", target, {"uid":uid})
