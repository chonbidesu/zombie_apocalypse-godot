extends RefCounted
## Street service on the simulation owner. A marker is a lead, never a roster.
const Field = preload("res://scripts/npc_utility/field_work.gd")
const Memory = preload("res://scripts/npc_utility/location_memory.gd")
const Supplies = preload("res://scripts/npc_utility/supplies.gd")
const Pref = preload("res://scripts/npc_utility/preferences.gd")
const RANGE := 8
const MAX_QUEUE := 5
const RETRY := 180


static func active(a: Dictionary) -> bool:
	return a.has("ap_session") and a.ap_session.primary in ["service", "recover"]


# Random districts lack Malton's advertised meeting places. Residents can
# agree on a churchyard from public geography without knowing who is there.
static func meeting(s, a: Dictionary) -> int:
	if s.world_mode != "random" or not a.get("npc_known_markers", []).is_empty(): return -1
	var home: Dictionary = s.blocks[a.home]
	var centre := Vector2i(home.x / 10,home.y / 10) * 10 + Vector2i(4,4)
	var best := -1
	var distance := 100
	for id in s.district_services.get(s.neighbourhood_key(home.x,home.y), []):
		var b: Dictionary = s.blocks[id]
		if b.type not in ["church","cemetery","cathedral"]: continue
		var d := centre.distance_squared_to(Vector2i(b.x,b.y))
		if d < distance:
			best = id
			distance = d
	return best


static func _entrance(s, site: Dictionary) -> bool:
	return s.is_building(site) and site.fort.is_empty() and site.ruin == 0 and site.barricade <= 4


# Use the same directed graph as ordinary travel. Deliberately walk outdoors
# on both legs. A fort crossing may need extra entry actions we haven't priced.
static func _path(s, start: int, goal: int) -> PackedInt64Array:
	if start == goal: return PackedInt64Array([start])
	var path: PackedInt64Array = s.query_route(start, goal)
	for id in path:
		if not s.blocks[id].fort.is_empty(): return PackedInt64Array()
	return path


static func _crowded(s, site: Dictionary) -> bool:
	for z in s.occupants(site, false):
		if not z.human and not z.down: return true
	return false


# Only use visible behaviour, current samples and the worker's own injuries.
# A queue alone isn't an attack. Treat overt aggression or evidence
# of dedicated zombies in a large crowd as a reason to pull back.
static func _survey(s, site: Dictionary) -> Dictionary:
	var count := 0
	var risk := 0
	var demand := 0
	for z in s.occupants(site, false):
		if z.human or z.down or z.dormant: continue
		count += 1
		if (z.pose == "attack" and s.now() - z.pose_at <= 15) or z.grasp_target >= 0:
			risk += 2
		if z.tagged_until <= s.minute or s.dna_human_training(z): demand += 1
		else: risk += 1
	if count > MAX_QUEUE and risk: risk += 2
	return {"count":count, "risk":risk, "demand":demand}


# Keep at most the eight landmark records. An empty or unserviceable visit
# stays closed until the worker sees new evidence, even across a reload.
static func _note(s, a: Dictionary, id: int, demand: int, risk: int, blocked: bool) -> void:
	if not a.has("service_memory"): a.service_memory = {}
	var records: Dictionary = a.service_memory
	if not records.has(str(id)) and records.size() >= 8:
		var oldest: String = records.keys()[0]
		for key in records:
			if records[key].at < records[oldest].at or (records[key].at == records[oldest].at and int(key) < int(oldest)):
				oldest = key
		records.erase(oldest)
	records[str(id)] = {"at":s.minute, "seen":s.minute, "demand":demand, "risk":risk, "blocked":blocked}


static func observe(s, a: Dictionary) -> void:
	if a.down or active(a): return
	for id: int in a.npc_known_markers:
		if id < 0 or id >= s.blocks.size(): continue
		var site: Dictionary = s.blocks[id]
		if not s.npc_site_visible(a, site) or (a.inside and s.current_block(a).id == id): continue
		_update_sighting(s, a, site)


# A visit can end with fewer patients than its peak. Compare with the last count.
# A clock change by itself never reopens a failed lead.
static func _update_sighting(s, a: Dictionary, site: Dictionary) -> void:
	var note: Dictionary = a.get("service_memory", {}).get(str(site.id), {})
	var view := _survey(s, site)
	var changed: bool = view.demand != note.get("remaining_demand", note.get("demand")) or view.risk != note.get("risk")
	if not changed:
		if not note.blocked: note.seen = s.minute
		return
	# A sighting updates confidence but does not count as a service visit.
	_note(s, a, site.id, view.demand, view.risk, view.demand == 0 or view.risk >= 2)
	a.service_memory[str(site.id)].at = note.get("at", -1)


static func valid(records: Variant, city: Dictionary) -> bool:
	if not records is Dictionary or records.size() > 8: return false
	for key in records:
		if not key is String or str(int(key)) != key or int(key) < 0 or int(key) >= city.blocks.size(): return false
		var record = records[key]
		if not record is Dictionary or not record.get("blocked") is bool: return false
		for name in ["at", "seen", "risk", "demand", "remaining_demand"]:
			if name == "remaining_demand" and not record.has(name): continue
			var v = record.get(name)
			if typeof(v) not in [TYPE_FLOAT, TYPE_INT] or v != int(v) or v < (-1 if name == "at" else 0): return false
			if v > (city.minute if name in ["at", "seen"] else 3 * city.actors.size() + 2): return false
			if name == "remaining_demand" and v > record.demand: return false
			record[name] = int(v)
	return true


static func depart(s, a: Dictionary, here: Dictionary) -> bool:
	if not a.inside or a.ap < Field.RESERVE + 7 or a.hp < 30 or a.infected or a.prefers_undead: return false
	if not s.has_skill(a, "necro_employment"): return false
	if a.has("ap_session") or a.has("field_site") or a.supply_goal >= 0 or not s.sessions.can_depart(): return false
	if s.world_events.event_for(a.id) != null or not _entrance(s, here): return false
	var stock := Supplies.syringes(a)
	var sampling: bool = not s.has_skill(a,"lab_experience") or not stock
	if s.item_kind(a, "dna_extractor").is_empty() or _crowded(s, here): return false
	for other in s.occupants(here, true):
		if not other.human and not other.down: return false
	s.observe_npc_landmarks(a)
	var best := -1
	var score := -INF
	var there := 0
	var back := 0
	var street := a.duplicate()
	street.inside = false
	var price: int = s.cost(street, "extract") + (0 if sampling else s.cost(street, "revive"))
	var fallback := meeting(s,a)
	if sampling and fallback < 0: return false
	var leads: Array = [fallback] if fallback >= 0 else a.get("npc_known_markers", [])
	for id: int in leads:
		if id < 0 or id >= s.blocks.size() or (a.avoid_site == id and a.avoid_until > s.minute): continue
		var site: Dictionary = s.blocks[id]
		var distance: int = s.scent_distance(a, site)
		# Existing field and world-event decisions own immediately visible patients.
		if distance <= 1 or distance > RANGE: continue
		var note: Dictionary = a.get("service_memory", {}).get(str(id), {})
		var age: int = s.minute - note.at if note.get("at", -1) >= 0 else 1440
		if id == fallback:
			if not note.is_empty() and age < (1440 if sampling else (720 if note.blocked else RETRY)): continue
		elif note.get("blocked", false) or age < RETRY: continue
		var demand_seen: int = note.get("remaining_demand", note.get("demand", 0))
		if not demand_seen and Field.dispatched(s, a, id, -1): continue
		var out := _path(s, here.id, id)
		var home := _path(s, id, here.id)
		if out.is_empty() or home.is_empty():
			_note(s, a, id, 0, 0, true)
			continue
		if _crowded(s, s.blocks[out[1]]): continue
		var travel: int = s.cost(a, "leave") + (out.size() - 1) * s.cost(street, "move")
		var reserve: int = s.cost(street, "enter") + (home.size() - 1) * s.cost(street, "move")
		# Require extra slack to investigate an unconfirmed queue. Visible
		# patients and the actual treatment retain the ordinary field budget.
		var margin := Field.RESERVE if demand_seen else Pref.service_margin(s, a, Field.RESERVE)
		if not s.ApSessions.funded(a, price, travel, reserve, margin): continue
		if out.size() + home.size() + 1 > s.ApSessions.SERVICE_FOLLOWUPS: continue
		var capacity := mini(stock, floori(float(a.ap - travel - reserve - margin) / price))
		var demand := mini(capacity, note.get("demand", 0))
		var value: float = (5 * demand - 6 * note.get("risk", 0)) * Memory.confidence(s.minute - note.get("seen", 0))
		value += minf(1.0, age / 720.0) - 0.35 * distance - 0.5 * (travel + reserve)
		if value > score or (value == score and id < best):
			best = id
			score = value
			there = travel
			back = reserve
	if best < 0: return false
	s.sessions.plan(s, a, "service", best, "revive", here.id, price, there, back, Field.RESERVE)
	a.ap_session.departure_hp = a.hp
	a.ap_session.demand = 0
	a.route.clear()
	if s._try(a, "leave"):
		Field.announce(s, here, best, -1)
		return true
	s.sessions.finish(a)
	return false


# The path is rechecked one legal step at a time. Don't follow an old supply
# route or spend a reserve on an unexpected detour.
static func _walk(s, a: Dictionary, path: PackedInt64Array, allow_queue: bool) -> bool:
	if path.size() < 2: return false
	var next: Dictionary = s.blocks[path[1]]
	if not s.npc_site_visible(a, next) or (not allow_queue and _crowded(s, next)): return false
	return s._try(a, "move", -1, {"dx":next.x - a.x, "dy":next.y - a.y, "free_run":false})


static func _treat(s, a: Dictionary, here: Dictionary, back: int) -> bool:
	var job: Dictionary = a.ap_session
	var people: Array = s.occupants(here, false)
	# A freshly standing patient can still be infected. Use a real kit
	# while in reach, before scanning the next person in line.
	if not s.item_kind(a,"first_aid_kit").is_empty():
		for t in people:
			if not t.human or t.down or not t.infected: continue
			if s.ApSessions.funded(a,s.cost(a,"heal",t.id),0,back,Field.RESERVE) and s._try(a,"heal",t.id): return true
	# Current DNA is stronger evidence than another untested lead. Recheck
	# compartment, standing state, sample, price and resolver after every action.
	for command in ["revive", "extract"]:
		for z in people:
			if z.human or z.down or z.dormant: continue
			if command == "revive" and not s.dna_human_training(z): continue
			if command == "extract" and z.tagged_until > s.minute: continue
			if not s.reason(a, command, z.id).is_empty(): continue
			var price: int = s.cost(a, command, z.id)
			if command == "extract" and s.has_skill(a,"lab_experience") and Supplies.syringes(a): price += s.cost(a, "revive")
			if not s.ApSessions.funded(a, price, 0, back, Field.RESERVE): continue
			if not s.npc_in_detail(a) and job.remaining < back + int(command == "extract"): continue
			s.sessions.plan(s, a, "service", here.id, "revive", job.safe_site, price, 0, back, Field.RESERVE, z.id)
			if s._try(a, command, z.id): return true
	return false


static func resume(s, a: Dictionary, here: Dictionary) -> bool:
	var job: Dictionary = a.ap_session
	if a.inside:
		s.sessions.finish(a)
		return false
	if job.primary == "recover" or job.secondary == "return": return _return(s, a, here)
	var site: Dictionary = s.blocks[job.goal]
	var home: Dictionary = s.blocks[job.safe_site]
	var seen: bool = s.npc_site_visible(a, site)
	var at_marker: bool = here.id == site.id
	var hurt: bool = a.hp < job.departure_hp or a.infected or a.grasped_by >= 0
	var supplied: bool = Supplies.syringes(a) > 0 and s.has_skill(a, "lab_experience")
	var safe: bool = not hurt and supplied and (not s.npc_site_visible(a, home) or (_entrance(s, home) and not _crowded(s, home)))
	var fallback: bool = site.id == meeting(s,a)
	if fallback and not supplied:
		safe = not hurt and not s.item_kind(a, "dna_extractor").is_empty() \
			and (not s.npc_site_visible(a,home) or (_entrance(s,home) and not _crowded(s,home)))
	if seen and not site.revive_point and not fallback:
		s.observe_npc_landmarks(a)
		_note(s, a, site.id, 0, 0, true)
	elif at_marker:
		var view := _survey(s, site)
		var path := _path(s, site.id, home.id)
		var back: int = (path.size() - 1) * s.cost(a, "move") + s.cost(a, "enter")
		var risk: int = view.risk + int(hurt) * 2
		job.demand = maxi(job.demand, view.demand)
		if safe and risk < 2 and not path.is_empty() and _treat(s, a, here, back):
			_note(s, a, site.id, job.demand, risk, false)
			return true
		# Keep the peak queue even when we cleared it. Only a supply or
		# budget stop with work remaining justifies an unprompted revisit.
		var limited: bool = not supplied or a.ap < back + Field.RESERVE + 2 or job.remaining <= back
		var retry: bool = limited and view.demand > 0 and risk < 2 and not path.is_empty()
		_note(s, a, site.id, job.demand, risk, not retry)
		if view.demand < job.demand:
			a.service_memory[str(site.id)].remaining_demand = view.demand
	elif safe and not _crowded(s, here) and not s.item_kind(a, "dna_extractor").is_empty():
		var out := _path(s, here.id, site.id)
		var back := _path(s, site.id, home.id)
		var step: int = s.cost(a, "move")
		var reserve: int = (back.size() - 1) * step + s.cost(a, "enter")
		if not out.is_empty() and not back.is_empty() and (not seen or _survey(s, site).risk < 2) \
				and s.ApSessions.funded(a, job.action_ap, (out.size() - 1) * step, reserve, Field.RESERVE) \
				and (s.npc_in_detail(a) or job.remaining >= out.size() + back.size()) \
				and _walk(s, a, out, out.size() == 2): return true
		_note(s, a, site.id, 0, 2, true)
	else:
		var risk := 2 if hurt or _crowded(s, here) else 0
		_note(s, a, site.id, 0, risk, true)
	job.secondary = "return"
	return _return(s, a, here)


# Return to the known departure entrance. A recovering patient prefers any
# accessible quiet cover in sight, then a remembered shelter or assigned home.
static func _return(s, a: Dictionary, here: Dictionary) -> bool:
	var job: Dictionary = a.ap_session
	var home: Dictionary = s.blocks[job.safe_site]
	var local: bool = s.npc_site_visible(a, home)
	var path := _path(s, here.id, home.id)
	var blocked: bool = path.is_empty() or (local and (not _entrance(s, home) or _crowded(s, home)))
	if path.size() > 1 and _crowded(s, s.blocks[path[1]]): blocked = true
	if job.primary == "recover" or blocked or a.ap <= s.scent_distance(a, home) + 1:
		var best := -INF
		for b in s.npc_local_sites(a):
			if not _entrance(s, b) or _crowded(s, b): continue
			var score: float = b.barricade + 5 * int(b.id == here.id)
			score += 2 * s.npc_planner.memory.lookup(a.id, b.id, Memory.Kind.SHELTER, s.minute)
			if score > best:
				best = score
				home = b
				path = _path(s, here.id, b.id)
				blocked = path.is_empty()
	if not blocked:
		job.safe_site = home.id
		if here.id == home.id:
			if s._try(a, "enter"): return true
		elif _walk(s, a, path, false): return true
	# No safe route left. Give subsequent turns back to normal emergency
	# behaviour, with no renewed invitation or speculative treatment.
	s.sessions.finish(a)
	a.field_site = -1
	return true
