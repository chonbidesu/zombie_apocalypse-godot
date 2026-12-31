extends RefCounted
## One local outdoor job. Recheck the street and the way back on each turn.
## A non-negative field_site is the work square, -1 means seeking cover.
const AI = preload("res://scripts/npc_ai.gd")
const C = preload("res://scripts/catalog.gd")
const RESERVE := 8 # Keep the ordinary low-AP recovery margin after entry.
const MAX_NOTICES := 4


# A brief report to the departure room, never a query for the worker's
# current location, inventory or future plans. A blind marker trip (-1)
# cannot suppress a newly observed individual. Treatment in reach wins.
static func dispatched(s, a: Dictionary, site: int, patient: int) -> bool:
	if not a.inside: return false
	var home: Dictionary = s.current_block(a)
	if not home.has("service_trips"): return false
	for trip in home.service_trips:
		if trip.site == site and trip.patient == patient and trip.at > s.minute - (30 if patient < 0 else 9):
			return true
	return false


static func announce(s, home: Dictionary, site: int, patient: int) -> void:
	if not home.has("service_trips"): home.service_trips = []
	var trips: Array = home.service_trips
	if trips.size() >= MAX_NOTICES: trips.pop_front()
	trips.append({"at":s.minute, "site":site, "patient":patient})


static func valid_notices(trips: Variant, city: Dictionary) -> bool:
	if not trips is Array or trips.size() > MAX_NOTICES: return false
	var limits := {"at":int(city.get("minute", -1)), "site":city.blocks.size()-1, "patient":city.actors.size()-1}
	for trip in trips:
		if not trip is Dictionary: return false
		for key in limits:
			var value = trip.get(key)
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or value != int(value): return false
			if value < (-1 if key == "patient" else 0) or value > limits[key]: return false
			trip[key] = int(value)
	return true


static func can_sample(s, a: Dictionary, z: Dictionary) -> bool:
	return not z.human and not z.down and z.tagged_until <= s.minute \
		and not (a.avoid_site == s.current_block(z).id and a.avoid_until > s.minute) \
		and s.has_skill(a, "necro_employment") and not s.item_kind(a, "dna_extractor").is_empty()


# Any trained scanner can use the same short, observed sampling outing
# at every level. No route to a remembered marker or unseen patient.
static func seek_sample(s, a: Dictionary, here: Dictionary) -> bool:
	if not s.has_skill(a,"necro_employment"): return false
	if not a.inside or here.ruin != 0 or a.hp < 30 or a.infected or a.ap < RESERVE + 3: return false
	if a.has("ap_session") or a.supply_goal >= 0 or not s.sessions.can_depart(): return false
	if s.item_kind(a, "dna_extractor").is_empty(): return false
	if depart(s, a, here): return true
	if street_danger(s, here) > 0: return false
	for site in s.npc_local_sites(a):
		if site.id == here.id: continue
		for id in s.spatial.get(site.id, []):
			var z: Dictionary = s.actors[id]
			if not z.inside and can_sample(s, a, z):
				if depart(s, a, site): return true
				break
	return false


static func street_danger(s, site: Dictionary, all_standing := false) -> int:
	var count := 0
	for id in s.spatial.get(site.id, []):
		var other: Dictionary = s.actors[id]
		if not other.human and not other.down and not other.inside and (all_standing or not other.wants_revive): count += 1
	return count


static func _entrance(s, site: Dictionary) -> bool:
	return s.is_building(site) and site.ruin == 0 and site.barricade <= 4


# Only consider streets visible now and within one legal hop of the job.
# A closed door or barricade is no evidence about the people on the other side.
static func _cover(s, a: Dictionary, site: Dictionary) -> Dictionary:
	if _entrance(s, site) and not (a.avoid_site == site.id and a.avoid_until > s.minute and a.home != site.id): return site
	var best: Dictionary = {}
	for b in s.npc_local_sites(a):
		if s.scent_distance(site, b) != 1 or not _entrance(s, b) or b.fort != site.fort: continue
		if a.avoid_site == b.id and a.avoid_until > s.minute: continue
		if site.type == "gatehouse" or street_danger(s, b) > 0: continue
		if b.id == a.home: return b
		if best.is_empty() or b.barricade > best.barricade: best = b
	return best


static func budget(s, a: Dictionary, site: Dictionary, command: String, target := -1, commit := false) -> bool:
	if a.hp < 30 or a.infected or not s.npc_site_visible(a, site): return false
	var here: Dictionary = s.current_block(a)
	var travel := 0
	if site.id != here.id:
		if site.fort != here.fort or street_danger(s, here) > 0: return false
		travel += s.cost(a, "move")
	if a.inside:
		# AI.go can stay indoors across a shared interior or Free Running hop.
		# Budget the exit from that building, otherwise from the origin.
		var exit_site := site if s.move_ends_inside(a, here, site) else here
		if exit_site.barricade > 4: return false
		var exiting := a
		if exit_site.id != here.id:
			exiting = a.duplicate()
			exiting.x = site.x
			exiting.y = site.y
		travel += s.cost(exiting, "leave")
	if street_danger(s, site) > 1: return false
	var shelter := _cover(s, a, site)
	if shelter.is_empty(): return false
	# Indoor scout discounts do not apply on the street.
	var street := a
	if a.inside:
		street = a.duplicate()
		street.inside = false
	var back: int = s.cost(street, "enter")
	if shelter.id != site.id: back += s.cost(street, "move")
	# A legal street treatment is the ordinary injection. Don't inspect an
	# unconfirmed patient's skills for the powered indoor exception.
	var price: int = s.cost(street, command)
	if not s.ApSessions.funded(a, price, travel, back, RESERVE): return false
	if commit:
		var follow := "return"
		if command == "extract" and s.has_skill(a, "lab_experience") and not s.item_kind(a, "syringe").is_empty() \
				and s.ApSessions.funded(a, price + s.cost(street, "revive"), travel, back, RESERVE):
			follow = "revive"
		s.sessions.plan(s, a, "field", site.id, follow, shelter.id, price, travel, back, RESERVE, target)
	return true


static func depart(s, a: Dictionary, site: Dictionary) -> bool:
	var here: Dictionary = s.current_block(a)
	var dispatch: bool = a.inside and not a.has("field_site")
	if not a.inside and here.id == site.id: return false
	if not s.npc_site_visible(a, site) or (a.avoid_site == site.id and a.avoid_until > s.minute): return false
	var target := -1
	var command := "extract"
	for z in s.occupants(site, false):
		if z.human or z.down or z.dormant: continue
		if dispatch and dispatched(s, a, site.id, z.id): continue
		if (z.id == 0 or s.dna_human_training(z)) and s.has_skill(a, "lab_experience") and not s.item_kind(a, "syringe").is_empty():
			target = z.id
			command = "revive"
			break
		if target < 0 and can_sample(s, a, z): target = z.id
	if target < 0 or not budget(s, a, site, command, target, true): return false
	var started: bool = s._try(a, "leave") if here.id == site.id else AI.go(s, a, site)
	if started and not a.down:
		a.field_site = site.id
		if dispatch: announce(s, here, site.id, target)
	else:
		s.sessions.finish(a)
		a.avoid_site = site.id
		a.avoid_until = s.minute + 150
	return started


static func avoid_fight(s, a: Dictionary, here: Dictionary) -> bool:
	# A fresh bite turns a protracted exchange into a losing fight. Spend
	# the escape reserve while a route out is still possible.
	if a.infected or a.hp <= 30:
		if s._try(a, "heal", a.id): return true
		if not a.inside: return withdraw(s,a,here)
		# With a weapon and no safe exit, keep defending the room.
		if AI.retreat(s,a,true): return true
	for item in a.inventory:
		if not AI.usable_weapon(a, item): continue
		var definition: Dictionary = C.ITEMS[item.kind]
		if definition.get("damage", 0) <= 0 or definition.get("fragile", false): continue
		if definition.has("capacity") and item.ammo == 0 and (a.ap < 2 or s.item_kind(a,definition.ammo_kind).is_empty()): continue
		return false
	if not a.inside: return withdraw(s, a, here)
	return escape_room(s, a, here)


static func escape_room(s, a: Dictionary, here: Dictionary) -> bool:
	# A breach is observable from inside. Don't turn around and re-enter on
	# the next turn if ordinary navigation first puts us on this street.
	if not AI.retreat(s, a, true):
		# There may be no other building in sight. A legal ground exit onto
		# a quiet neighbouring street is still better than punching.
		if not _break_contact(s, a, here): return false
		# The old home is now the known breach. Reassess entrances from
		# the new street on the next invitation, even for a former resident.
		a.supply_goal = -1
		a.supply_kind = ""
		s.sessions.finish(a)
	a.avoid_site = here.id
	a.avoid_until = s.minute + 150
	if not a.inside: a.field_site = -1
	return true


static func withdraw(s, a: Dictionary, here: Dictionary) -> bool:
	a.field_site = -1
	var shelter := _cover(s, a, here)
	if not shelter.is_empty():
		var travel: int = 0 if here.id == shelter.id else s.cost(a, "move")
		s.sessions.plan(s, a, "return", shelter.id, "", shelter.id, s.cost(a, "enter"), travel, 0, RESERVE)
		var moved: bool = s._try(a, "enter") if here.id == shelter.id else AI.go(s, a, shelter)
		if moved:
			if a.inside: a.erase("field_site")
			return true
	# No confirmed entrance. Break contact if a quiet street is reachable.
	if street_danger(s, here) > 0 and _break_contact(s, a, here): return true
	a.erase("field_site")
	s.sessions.finish(a)
	return false


static func _break_contact(s, a: Dictionary, here: Dictionary) -> bool:
	for b in s.npc_local_sites(a):
		if b.id == here.id or b.fort != here.fort or street_danger(s, b) > 0: continue
		var step := {"dx":b.x - a.x, "dy":b.y - a.y, "free_run":false}
		if not s.move_ends_inside(a, here, b, step) and s._try(a, "move", -1, step):
			a.route.clear()
			return true
	return false


static func turn(s, a: Dictionary, here: Dictionary, people: Array) -> bool:
	if a.inside and not a.has("field_site"): return false
	var job: int = a.get("field_site", here.id)
	if job >= 0 and job != here.id and not a.inside and street_danger(s, here) > 0:
		# A target may have moved onto the doorstep while we were leaving.
		job = here.id
		a.field_site = job
	if a.inside or job != here.id:
		if a.inside and people.any(func(t): return not t.human and not t.down):
			a.erase("field_site")
			s.sessions.finish(a)
			return false
		if job >= 0:
			var site: Dictionary = s.blocks[job]
			if s.npc_site_visible(a, site):
				for z in s.occupants(site, false):
					if can_sample(s, a, z) or (not z.human and s.dna_human_training(z) and s.has_skill(a, "lab_experience") and not s.item_kind(a, "syringe").is_empty()):
						if depart(s, a, site): return true
						break
		a.erase("field_site")
		if a.inside: s.sessions.finish(a)
		return not a.inside and withdraw(s, a, here)

	var working: bool = a.has("field_site") or a.last_action in ["extract", "heal", "revive", "tag"]
	if working and a.last_action == "extract" and a.get("npc_necro_start", false) and s.skill_reason(a, "lab_experience").is_empty():
		return withdraw(s, a, here)
	# Finish an existing, locally confirmed treatment before leaving.
	if working and s.has_skill(a, "lab_experience") and not s.item_kind(a, "syringe").is_empty():
		var plan: Dictionary = a.get("ap_session", {})
		# Re-identify the sampled patient among people still present. Never
		# follow a moved actor by reading a remote roster position.
		if a.last_action == "extract" and plan.get("secondary") == "revive":
			for z in people:
				if z.id == plan.target and not z.human and s.dna_human_training(z):
					if budget(s, a, here, "revive", z.id, true) and s._try(a, "revive", z.id): return true
					return withdraw(s, a, here)
		for z in people:
			if not z.human and s.dna_human_training(z) and budget(s, a, here, "revive", z.id, true) and s._try(a, "revive", z.id): return true
	if s.has_skill(a, "necro_employment") and not s.item_kind(a, "dna_extractor").is_empty():
		for z in people:
			if not can_sample(s, a, z): continue
			working = true
			if not budget(s, a, here, "extract", z.id, true): break
			if s._try(a, "extract", z.id): return true
			# A rejected sample (e.g. Brain Rot) is not an action or XP.
			# Remember the failed lead instead of repeatedly leaving for it.
			a.avoid_site = here.id
			a.avoid_until = s.minute + 150
			break
	return working and withdraw(s, a, here)
