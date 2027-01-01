extends RefCounted
## Daily coverage and service observations. Never offer this data to a planner.

const Levels = preload("res://scripts/simulation_levels.gd")

var topology := ""
var work := {}
var prior_work := {}


func encounter_level(city, site: int) -> String:
	var tier: int = Levels.Level.ACTIVE if city.simulation_levels == null else city.simulation_levels.level_at(site)
	return Levels.Level.keys()[tier]


func count(counts: Dictionary, key: String, n := 1) -> void:
	counts[key] = counts.get(key, 0) + n


func command(city, a: Dictionary, action: String) -> void:
	var tier := encounter_level(city, city.current_block(a).id)
	var side := "human" if a.human else ("seeker" if a.wants_revive else "hunter")
	var room := "inside" if a.inside else "outside"
	var key := "%s/%s/%s/%s" % [tier, room, side, action]
	count(work, key)


func snapshot(city) -> Dictionary:
	var blocks := {}
	var coverage := {}
	for name in Levels.Level.keys():
		coverage[name] = {"sites":0, "population":0, "states":[0, 0, 0, 0, 0, 0, 0], "seeking":0}
	var geometry := []
	for b: Dictionary in city.blocks:
		var tier := encounter_level(city, b.id)
		coverage[tier].sites += 1
		if topology.is_empty():
			geometry.append([b.id, b.type, b.name, b.get("fort", ""), b.get("zoo", ""),
				b.get("complex", ""), b.revive_point])
		if b.type == "necrotech_lab":
			count(blocks, tier + "/labs")
			if b.ruin == 0: count(blocks, tier + "/usable_labs")
			if city.powered(b): count(blocks, tier + "/powered_labs")
	if topology.is_empty(): topology = JSON.stringify(geometry).sha256_text()
	var service := {}
	var ownership := []
	for a: Dictionary in city.actors:
		if not a.id: continue
		var member: Dictionary = city.population_registry.membership(a.id)
		ownership.append([member, city.npc_schedule.due_step(a.id), city.sessions.arrivals.due_step(a.id)])
		var tier := encounter_level(city, member.site)
		var entry: Dictionary = coverage[tier]
		entry.population += 1
		entry.states[member.state] += 1
		entry.seeking += int(member.seeking)
		var key := tier + ("/inside" if a.inside else "/outside")
		if member.seeking:
			var b: Dictionary = city.blocks[member.site]
			if not city.has_skill(a, "brain_rot") or (a.inside and b.type == "necrotech_lab" and city.powered(b)):
				count(service, key + "/susceptible_seekers")
				if not a.inside and b.revive_point: count(service, key + "/at_marker")
				var actionable := false
				for id in city.spatial[member.site]:
					var worker: Dictionary = city.actors[id]
					if id and worker.human and not worker.down and city.reason(worker, "revive", a.id).is_empty():
						actionable = true
						break
				count(service, key + ("/actionable_patient" if actionable else "/no_legal_injector"))
		if not a.human or a.down or not city.has_skill(a, "lab_experience"): continue
		count(service, key + "/technicians")
		if not city.item_kind(a, "syringe").is_empty(): count(service, key + "/stocked_technicians")
		if a.inside and city.blocks[member.site].type == "necrotech_lab":
			count(service, key + "/technicians_at_lab")
	var delta := {}
	for key in work:
		var n: int = work[key] - prior_work.get(key, 0)
		if n: delta[key] = n
	prior_work = work.duplicate()
	return {"topology_sha256":topology, "world_config":city.world_config, "width":city.width, "height":city.height,
		"deadline_clock":city.deadline_aware, "full_recovery":city.npc_full_recovery,
		"neighbourhood_interval":city.neighbourhood.interval_minutes, "strategic_interval":city.strategic.interval_minutes,
		"coverage":coverage, "service":service, "sites":blocks, "commands_since_census":delta,
		"ownership_sha256":JSON.stringify([ownership, city.neighbourhood.save_work(),
			city.strategic.save_work(), city.world_events.data()]).sha256_text(),
		"levels":city.simulation_levels.diagnostics() if city.simulation_levels != null else {}}
