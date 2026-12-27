extends RefCounted
## Geography and occupied NPC sites. No actor copies, anonymous residents or
## mutable stock estimates. Only the simulation owner may read the live census.

const Registry = preload("res://scripts/population_registry.gd")
const World = preload("res://scripts/world_builder.gd")
const Catalog = preload("res://scripts/catalog.gd")
const VSB: int = Catalog.BARRICADE_MAX_STRENGTH[4]
const TREND_MINUTES := 360
const PUBLIC_RESOURCES := ["hospital", "police_department", "fire_station",
	"mall", "factory", "warehouse", "auto_repair"]

class Suburb:
	var name: String
	var sites: Array[int] = []
	var buildings: Array[int] = []
	var landmarks: Array[int] = []
	var occupied: Dictionary[int, bool] = {}
	# First reachable squares across each border, including diagonal moves.
	var exits: Dictionary[int, Array] = {}
	var arrivals := 0
	var departures := 0

var regions: Array[Suburb] = []
var by_site := PackedInt32Array()


func rebuild(s) -> void:
	regions.clear()
	by_site.resize(s.blocks.size())
	var names := {}
	for b: Dictionary in s.blocks:
		var label: String = b.get("suburb", s.world_title)
		if s.world_mode == "random":
			# Also covers old generated saves without district labels.
			label = World.district_name(b.x, b.y)
		if not names.has(label):
			names[label] = regions.size()
			var region := Suburb.new()
			region.name = label
			regions.append(region)
		var id: int = names[label]
		by_site[b.id] = id
		var r := regions[id]
		r.sites.append(b.id)
		if s.is_building(b): r.buildings.append(b.id)
		if b.type in PUBLIC_RESOURCES: r.landmarks.append(b.id)
	# The directed navigation graph already accounts for fort walls and gates.
	for site in by_site.size():
		var r := regions[by_site[site]]
		for other in s.navigation.get_point_connections(site):
			var next := by_site[other]
			if next == by_site[site]: continue
			if not r.exits.has(next): r.exits[next] = []
			if not r.exits[next].has(other): r.exits[next].append(other)
	reindex(s.spatial)


func reindex(spatial: Dictionary) -> void:
	for r in regions: r.occupied.clear()
	for site: int in spatial:
		var ids: Array = spatial[site]
		if ids.back() != 0: regions[by_site[site]].occupied[site] = true


func relocated(a: Dictionary, origin: Array, from: int, to: int) -> bool:
	if a.id == 0: return false
	var source := regions[by_site[from]]
	var destination := regions[by_site[to]]
	if origin.is_empty() or origin.back() == 0: source.occupied.erase(from)
	destination.occupied[to] = true
	# Count actual walks at all detail levels, excluding forced corpse disposal.
	if source != destination and a.last_action == "move" and not a.down:
		source.departures += 1
		destination.arrivals += 1
		return true
	return false


## Derive a current snapshot on request from just one suburb, including active
## and neighbourhood sites. Never use this privileged view for NPC targeting.
func statistics(s, id: int) -> Dictionary:
	var r := regions[id]
	var cutoff := maxi(-1, s.minute - TREND_MINUTES)
	var result := {"name":r.name, "minute":s.minute, "area":r.sites.size(), "buildings":r.buildings.size(),
		"resources":r.landmarks.size(), "types":{}, "barricaded":0, "barricade_strength":0,
		"ruins":0, "ransacked":0, "generators":0, "powered":0, "viable_shelters":0,
		"occupied_shelters":0, "labs":0, "powered_labs":0, "revive_points":0,
		"technicians":0, "revival_capacity":0, "total":0, "seeking":0,
		"constructors":0, "equipped_constructors":0, "running_constructors":0, "ransackers":0,
		"arrivals":r.arrivals, "departures":r.departures,
		"accessible_safehouses":0, "held_safehouses":0, "vsb_entries":0, "connected_refuges":0,
		"heavy":0, "under_siege":0, "contested":0, "repair_ap":0,
		"functional_resources":0, "powered_resources":0, "functional_hospitals":0,
		"functional_labs":0, "recent":{"minutes":TREND_MINUTES, "pounded":0, "breached":0,
		"secured":0, "ruined":0, "repaired":0}}
	for key in Registry.COUNT_KEYS: result[key] = 0
	for site in r.sites:
		var b: Dictionary = s.blocks[site]
		if b.revive_point: result.revive_points += 1
		if not s.is_building(b): continue
		result.types[b.type] = result.types.get(b.type, 0) + 1
		var strength: int = s.barricade_strength(b)
		result.barricade_strength += strength
		if strength > 0: result.barricaded += 1
		if b.ruin >= 3:
			result.ruins += 1
			if b.ruined_at > cutoff: result.recent.ruined += 1
		elif b.ruin > 0: result.ransacked += 1
		if b.ruin > 0: result.repair_ap += s.repair_cost(b)
		if b.last_pounding > cutoff: result.recent.pounded += 1
		if b.get("last_secured", -1) > cutoff: result.recent.secured += 1
		if b.get("last_breach", -1) > cutoff: result.recent.breached += 1
		if b.get("last_repaired", -1) > cutoff: result.recent.repaired += 1
		if b.generator: result.generators += 1
		if s.powered(b): result.powered += 1
		if b.type == "necrotech_lab":
			result.labs += 1
			if s.powered(b): result.powered_labs += 1
		if b.ruin == 0 and b.barricade <= 4: result.viable_shelters += 1
		_assess_building(s, b, strength, result)
	for site in r.occupied:
		var counts: Dictionary = s.population_registry.counts(site)
		for key in counts: result[key] += counts[key]
		if counts.survivors_inside > 0 and s.is_building(s.blocks[site]):
			result.occupied_shelters += 1
		for actor_id: int in s.spatial[site]:
			var a: Dictionary = s.actors[actor_id]
			if actor_id == 0 or a.down: continue
			if not a.human:
				if not a.wants_revive and s.has_skill(a, "ransack"): result.ransackers += 1
				continue
			if s.has_skill(a, "construction"):
				result.constructors += 1
				if s.has_skill(a, "free_running"): result.running_constructors += 1
				if not s.item_kind(a, "toolbox").is_empty(): result.equipped_constructors += 1
			if not s.has_skill(a, "lab_experience"): continue
			result.technicians += 1
			for item in a.inventory:
				if item.kind == "syringe": result.revival_capacity += 1
	result.zombie_pressure = result.zombies_inside + result.zombies_outside - result.seeking
	result.survivors = result.survivors_inside + result.survivors_outside
	# Ransacked rooms can still be repaired in one action. Long-term ruin
	# debt is reported separately so time alone cannot change the condition.
	result.structural_condition = 1.0 - (result.ruins + 0.5 * result.ransacked) / maxi(1, result.buildings)
	var pressure: int = result.zombie_pressure + result.contested + result.under_siege
	result.immediate_danger = float(pressure) / maxi(1, pressure + result.survivors)
	result.classification = _classify(result)
	return result


func _hostiles(s, site: int, inside: bool) -> bool:
	for id: int in s.spatial.get(site, []):
		var a: Dictionary = s.actors[id]
		if id != 0 and a.inside == inside and not a.human and not a.down and not a.wants_revive:
			return true
	return false


func _linked(s, b: Dictionary) -> bool:
	if b.npc_entry < 0: return false
	var entry: Dictionary = s.blocks[b.npc_entry]
	return entry.npc_ingress and entry.ruin == 0 and s.is_building(entry) and entry.barricade <= 4 \
		and s.scent_distance(b, entry) == 1 and s.free_run_connection(entry, b) \
		and not _hostiles(s, entry.id, false) and not _hostiles(s, entry.id, true)


func _assess_building(s, b: Dictionary, strength: int, result: Dictionary) -> void:
	var occupied: bool = not s.population_registry.ids_at(b.id, Registry.State.SURVIVOR_INSIDE).is_empty()
	var invaded := _hostiles(s, b.id, true)
	var besieged := _hostiles(s, b.id, false)
	if occupied and invaded: result.contested += 1
	if occupied and besieged: result.under_siege += 1
	if strength > VSB: result.heavy += 1
	if b.ruin > 0 or invaded: return
	var street := strength <= VSB and not besieged
	var linked := _linked(s, b)
	if linked: result.connected_refuges += 1
	if street and strength == VSB: result.vsb_entries += 1
	if not street and not linked: return
	if strength > 0 or s.doors_closed(b):
		result.accessible_safehouses += 1
		if occupied: result.held_safehouses += 1
	if b.type in PUBLIC_RESOURCES or b.type == "necrotech_lab":
		result.functional_resources += 1
		if s.powered(b): result.powered_resources += 1
		if b.type == "hospital": result.functional_hospitals += 1
		if b.type == "necrotech_lab": result.functional_labs += 1


## Read-only balance bands. There is no previous colour, quota, or simulation
## feedback. An abandoned ruin can become dangerous without any new damage.
func _classify(r: Dictionary) -> String:
	if r.survivors == 0 and r.zombie_pressure == 0: return "GREY"
	if r.structural_condition <= 0.35 and r.held_safehouses == 0 \
			and r.survivors + r.zombie_pressure <= r.buildings / 10: return "GREY"
	if r.immediate_danger >= 0.60 or (r.immediate_danger >= 0.50 and r.held_safehouses == 0):
		return "RED"
	var recent: Dictionary = r.recent
	var losing := int(recent.breached + recent.ruined) > int(recent.secured + recent.repaired)
	if r.immediate_danger >= 0.35 or r.structural_condition < 0.50 or losing: return "ORANGE"
	var services: int = r.resources + r.labs
	var supplied: bool = services == 0 or (r.functional_resources * 2 >= services \
		and (r.powered_resources > 0 or r.vsb_entries > 0))
	if r.structural_condition >= 0.80 and r.immediate_danger <= 0.20 and supplied \
			and r.held_safehouses > 0 and r.contested == 0 and recent.pounded <= recent.secured:
		return "GREEN"
	return "YELLOW"
