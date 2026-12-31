extends RefCounted
## Choose shared leads from ordinary local observations. No city census,
## hidden staffing, private seeker preference or player-relative targets.

const Event = preload("res://scripts/world_event.gd")
const AI = preload("res://scripts/npc_ai.gd")
const Planner = preload("res://scripts/npc_utility/planner.gd")
const Shelter = preload("res://scripts/shelter_work.gd")


static func siege(b: Dictionary) -> String:
	return Event.MALL if b.type == "mall" else Event.SIEGE


static func hunt(s, b: Dictionary, ids: Array[int]) -> Array:
	var scout: Dictionary = s.actors[ids[0]]
	if s.is_building(b):
		if b.ruin >= 3: return [Event.DISPERSE, b.id]
		if scout.inside or b.barricade > 0 or s.powered(b): return [siege(b), b.id]
	var prey: Dictionary = s._visible_human(scout)
	if not prey.is_empty(): return [Event.HORDE, s.current_block(prey).id] if ids.size() >= 3 else []
	var light: Dictionary = s.nearby_light(scout)
	if not light.is_empty() and light.ruin < 3 and not _avoided(s, scout, light):
		return [siege(light), light.id]
	var best := -1
	var pressure := -1
	for site: Dictionary in s.npc_local_sites(scout):
		if site.barricade == 0 or site.ruin >= 3 or _avoided(s, scout, site): continue
		var count := Planner._outside_hostiles(s, site)
		if count > pressure:
			best = site.id
			pressure = count
	if best >= 0: return [siege(s.blocks[best]), best]
	if ids.size() < 3: return []
	var goal: int = s.strategic.travel_target(s, scout, b)
	if goal < 0:
		# An isolated custom district can still support a local roaming pack.
		var options: Array[int] = []
		for site: Dictionary in s.npc_local_sites(scout):
			if site.id != b.id and not _avoided(s, scout, site) and s.navigation.are_points_connected(b.id, site.id, false):
				options.append(site.id)
		if options.is_empty(): return []
		goal = options[s.abstract_rng(b.id, s.clock_step, "horde").randi_range(0, options.size() - 1)]
	return [Event.HORDE, goal]


static func _avoided(s, a: Dictionary, b: Dictionary) -> bool:
	return a.avoid_site == b.id and a.avoid_until > s.minute


static func survival(s, b: Dictionary, ids: Array[int], pool, outside) -> Array:
	var scout: Dictionary = s.actors[ids[0]]
	var retreat: bool = pool.threats.size() >= pool.humans.size() * 2.5 or (scout.inside and
		Planner.breach_pressure(outside.attackers.size(), s.barricade_strength(b), pool.builders.size()) >= 0.85)
	if retreat:
		var shelter := AI.retreat_target(s, scout, b)
		if not shelter.is_empty(): return [Event.MIGRATE, shelter.id]
	if not pool.threats.is_empty(): return []
	if scout.inside and b.ruin > 0:
		if b.ruin < 3 or ids.any(func(id): return pool.mechanics.has(id)):
			return [Event.LAB if b.type == "necrotech_lab" else Event.RECLAIM, b.id]
		return []
	if outside.threats.is_empty():
		for id in ids:
			var a: Dictionary = s.actors[id]
			if a.hp <= 22 or a.infected: continue
			if a in pool.technicians:
				# A single visible patient only needs the ordinary individual
				# dispatch. Form a pair for a queue, with separate targets.
				var minimum := 2 if s.behaviour_policy == s.BehaviourPolicy.REVISED else 1
				var marker: Dictionary = s.npc_planner.service_target(s, a, minimum)
				if not marker.is_empty(): return [Event.REVIVE, marker.id, id]
			if pool.mechanics.has(id):
				var damage := Shelter.reclaim_target(s, a, b)
				if not damage.is_empty():
					var lab: bool = s.visible_type(damage, a) == "necrotech_lab"
					return [Event.LAB if lab else Event.RECLAIM, damage.id, id]
			if not s.item_kind(a, "fuel_can").is_empty() or not s.item_kind(a, "portable_generator").is_empty():
				for site: Dictionary in s.npc_local_sites(a):
					if s.visible_type(site, a) != "necrotech_lab" or site.ruin > 0 or s.powered(site): continue
					if site.fort != b.fort or site.barricade > 4 or Planner._outside_hostiles(s, site) > 0: continue
					if site.generator or not s.item_kind(a, "portable_generator").is_empty(): return [Event.LAB, site.id, id]
	if scout.inside:
		if s.can_barricade(b) and ids.any(func(id): return pool.builders.has(id)) and (b.barricade < 4 or not outside.threats.is_empty()):
			return [Event.SHELTER, b.id]
		return []
	if s.is_building(b) and b.ruin == 0 and b.barricade <= 4:
		return [Event.SHELTER, b.id]
	var shelter := AI.retreat_target(s, scout, b)
	var goal: int = s.strategic.travel_target(s, scout, b) if shelter.is_empty() else shelter.id
	return [Event.MIGRATE, goal] if goal >= 0 else []


# Only commit a pair to an optional neighbouring job. Unmatched workers
# still have their normal individual plans. Evacuations never use this cap.
static func work_party(s, ids: Array[int], pool, kind: String, lead: int) -> Array[int]:
	var worker: Dictionary = s.actors[lead]
	if worker.hp < 30 or worker.ap < 16 or worker.infected: return []
	var partner := -1
	var best := 0
	for id in ids:
		var a: Dictionary = s.actors[id]
		if id == lead or a.hp < 30 or a.ap < 16 or a.infected: continue
		if pool.builders.size() == 1 and pool.builders.has(id): continue
		var fit := 1
		if a in pool.medics: fit = 2
		if kind == Event.LAB:
			for item in ["fuel_can", "portable_generator"]:
				if s.item_kind(worker, item).is_empty() and not s.item_kind(a, item).is_empty(): fit = 3
		if kind == Event.REVIVE and a not in pool.technicians: continue
		if fit > best:
			best = fit
			partner = id
	if partner < 0: return []
	return [lead, partner]


static func safe_approach(s, a: Dictionary, goal: Dictionary, kind: String) -> bool:
	if a.hp <= 22 or a.infected or a.ap <= 8 or _avoided(s, a, goal): return false
	if not s.npc_site_visible(a, goal): return true
	if Planner._outside_hostiles(s, goal) > 0 and kind != Event.REVIVE: return false
	if kind == Event.REVIVE: return goal.revive_point
	if goal.barricade > 4 and not s.can_free_run_between(a, s.current_block(a), goal): return false
	return goal.ruin == 0 or kind in [Event.LAB, Event.RECLAIM]


static func can_serve(s, e: Event, marker: Dictionary) -> bool:
	for id in e.participants:
		var worker: Dictionary = s.actors[id]
		if not s.npc_site_visible(worker, marker): continue
		if s.npc_planner.service_target(s, worker).get("id", -1) == marker.id: return true
	return false


static func has_worker(s, e: Event, skill: String) -> bool:
	for id in e.participants:
		var a: Dictionary = s.actors[id]
		if s.current_block(a).id == e.objective and not s.npc_is_offline(a) and s.has_skill(a, skill): return true
	return false
