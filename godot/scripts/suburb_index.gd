extends RefCounted
## Geography and occupied NPC sites. No actor copies, anonymous residents or
## mutable stock estimates. Only the simulation owner may read the live census.

const Registry = preload("res://scripts/population_registry.gd")
const World = preload("res://scripts/world_builder.gd")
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
	var result := {"name":r.name, "area":r.sites.size(), "buildings":r.buildings.size(),
		"resources":r.landmarks.size(), "types":{}, "barricaded":0, "barricade_strength":0,
		"ruins":0, "ransacked":0, "generators":0, "powered":0, "viable_shelters":0,
		"occupied_shelters":0, "labs":0, "powered_labs":0, "revive_points":0,
		"technicians":0, "revival_capacity":0, "total":0, "seeking":0,
		"arrivals":r.arrivals, "departures":r.departures}
	for key in Registry.COUNT_KEYS: result[key] = 0
	for site in r.sites:
		var b: Dictionary = s.blocks[site]
		if b.revive_point: result.revive_points += 1
		if not s.is_building(b): continue
		result.types[b.type] = result.types.get(b.type, 0) + 1
		var strength: int = s.barricade_strength(b)
		result.barricade_strength += strength
		if strength > 0: result.barricaded += 1
		if b.ruin >= 3: result.ruins += 1
		elif b.ransack_hits > 0: result.ransacked += 1
		if b.generator: result.generators += 1
		if s.powered(b): result.powered += 1
		if b.type == "necrotech_lab":
			result.labs += 1
			if s.powered(b): result.powered_labs += 1
		if b.ruin == 0 and b.barricade <= 4: result.viable_shelters += 1
	for site in r.occupied:
		var counts: Dictionary = s.population_registry.counts(site)
		for key in counts: result[key] += counts[key]
		if counts.survivors_inside > 0 and s.is_building(s.blocks[site]):
			result.occupied_shelters += 1
		for actor_id: int in s.spatial[site]:
			var a: Dictionary = s.actors[actor_id]
			if actor_id == 0 or a.down or not a.human or not s.has_skill(a, "lab_experience"): continue
			result.technicians += 1
			for item in a.inventory:
				if item.kind == "syringe": result.revival_capacity += 1
	result.zombie_pressure = result.zombies_inside + result.zombies_outside - result.seeking
	return result
