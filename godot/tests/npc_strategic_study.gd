extends "res://tests/npc_collapse_study.gd"
## Headless counterfactual. Keep the real strategic scheduler and resolver.
## No radial player footprint or promotions to another simulation level.
const S0Observer = preload("res://tests/npc_s0_campaign_observer.gd")

class AllStrategic extends Levels:
	static func for_city(s):
		if s.actors.is_empty(): return null
		return AllStrategic.new(s.blocks, Vector2i(s.width, s.height), Vector3i.ZERO, Vector2i(-1, -1))

	func move_player(_cell: Vector2i) -> void:
		pass

	func activate_until(_site: int, _until_step: int) -> void:
		pass


class StrategicReload extends Cohort.Sim:
	# Reconcile world events under the same level membership at load.
	# Do not apply the experimental opening to a populated save.
	func _reset_simulation_levels(_history: Dictionary = {}) -> void:
		simulation_levels = AllStrategic.for_city(self)


class RemoteCity extends Study:
	var player_contacts := 0
	var stop_on_collapse := OS.get_environment("NPC_STOP_ON_COLLAPSE") == "1"
	var low_days := 0
	var prior_returns := 0
	var stranded_days := 0
	var field := {"kills":0, "unarmed":0, "gun":0, "axe":0, "wasted":0, "repeat_entries":0}
	var recent := {}
	var infection_deaths := 0
	var s0 := S0Observer.new() if OS.get_environment("NPC_S0_CAMPAIGN") == "1" else null

	func _reset_simulation_levels(_history: Dictionary = {}) -> void:
		simulation_levels = AllStrategic.for_city(self)

	# Actor zero is required by the engine and save format. Keep the slot
	# out of all live occupancy and targeting, including collective pools.
	func reindex_spatial() -> void:
		super.reindex_spatial()
		var site: int = current_block(player()).id
		spatial[site].erase(0)
		if spatial[site].is_empty(): spatial.erase(site)

	func nearby(a: Dictionary, b: Dictionary) -> bool:
		return a.get("id", -1) != 0 and b.get("id", -1) != 0 and super.nearby(a, b)

	func _action_observable(_a: Dictionary, _command: String, _target_id: int, _data: Dictionary) -> bool:
		return false

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		if s0 != null and a.id: s0.command(self, a, command)
		if not a.id or target_id == 0: player_contacts += 1
		var strike: bool = a.human and command == "attack"
		var sick: bool = a.human and a.infected
		if strike:
			var weapon := weapon_for_action(a, data)
			if weapon.is_empty() or data.get("unarmed", false): field.unarmed += 1
			elif weapon.kind == "fire_axe": field.axe += 1
			elif C.ITEMS[weapon.kind].has("capacity"): field.gun += 1
		if command == "revive" and not actors[target_id].original_human: field.wasted += 1
		if not a.human and not a.wants_revive and command == "enter":
			var sites: Array = recent.get(a.id, [])
			var id: int = current_block(a).id
			if id in sites: field.repeat_entries += 1
			sites.append(id)
			if sites.size() > 4: sites.pop_front()
			recent[a.id] = sites
		super.execute(a, command, target_id, data)
		if sick and not a.human and a.down: infection_deaths += 1
		if strike and actors[target_id].down: field.kills += 1

	func population_errors() -> PackedStringArray:
		# The standard consistency check requires actor zero. Include the
		# placeholder in an audit copy only, never the gameplay index.
		var audit_index := spatial.duplicate()
		var site: int = current_block(player()).id
		audit_index[site] = [0] + spatial.get(site, [])
		var errors := population_registry.integrity_errors(actors, Vector2i(width, height), audit_index)
		errors.append_array(world_events.integrity_errors(self))
		return errors

	func sample() -> Dictionary:
		var r := super.sample()
		if r.has("error"): return r
		if s0 != null:
			if not arm.is_empty() or stop_on_collapse: return {"error":"S0 requires ordinary release and a fixed horizon"}
			r.s0 = s0.snapshot(self)
		var levels := simulation_levels.diagnostics()
		if levels.strategic != blocks.size() or levels.membership_changes or r.planner_calls or player_contacts or r.player_deaths:
			return {"error":"Player interaction or non-strategic dispatch"}
		r.districts = []
		for id in regions.regions.size():
			var area := regions.statistics(self, id)
			r.districts.append([area.name,area.classification,area.survivors,area.zombie_pressure,area.seeking,area.ruins,area.held_safehouses])
		r.strategic_sites = levels.strategic
		r.assessments = strategic.assessments
		r.human_ap = 0
		r.hunter_ap = 0
		r.buyer_count = 0
		r.field = field.duplicate()
		r.field.infection_deaths = infection_deaths
		r.generalists = 0
		r.axes = 0
		r.scanners = 0
		r.queued = 0
		r.critical = 0
		if stop_on_collapse:
			low_days = low_days + 1 if r.humans <= humans_at_start / 10 and r.revivifying == 0 and returns == prior_returns else 0
			var stranded: bool = r.humans <= humans_at_start / 5 and not r.revivifying and returns == prior_returns \
				and not r.classes.has("YELLOW") and not r.classes.has("GREEN")
			stranded_days = stranded_days + 1 if stranded else 0
			prior_returns = returns
			r.collapsed = low_days >= 3 or stranded_days >= 7 or (r.humans == 0 and r.revivifying == 0)
			r.stranded_days = stranded_days
		r.former_humans = {"hunting":0,"seeking":0,"dead":0}
		for key in r.behaviour:
			if not "/STRATEGIC/" in key: return {"error":"Non-strategic actor time"}
			if key.ends_with("/survivor"): r.human_ap += r.behaviour[key].get("spent_ap", 0)
			if key.ends_with("/zombie"): r.hunter_ap += r.behaviour[key].get("spent_ap", 0)
		for a in actors:
			if not a.id or not a.original_human: continue
			if a.human and not a.down:
				if a.infected and a.hp <= 1: r.critical += 1
				if not item_kind(a, "fire_axe").is_empty(): r.axes += 1
				if not item_kind(a, "dna_extractor").is_empty(): r.scanners += 1
				if has_skill(a,"lab_experience") and has_skill(a,"construction") and has_skill(a,"first_aid") and (has_skill(a,"axe_proficiency") or has_skill(a,"pistol_training")): r.generalists += 1
			elif a.wants_revive and not a.down and not a.inside and (current_block(a).revive_point or current_block(a).type in ["church","cemetery","cathedral"]): r.queued += 1
			if a.human and not a.down and records[a.id].human_skill_purchases: r.buyer_count += 1
			if a.human: continue
			var state := "dead" if a.down else ("seeking" if a.wants_revive else "hunting")
			r.former_humans[state] += 1
		# Avoid a full job-by-form matrix per day on multi-year campaigns.
		r.erase("behaviour")
		return r


func create_city() -> City:
	return RemoteCity.new()


func create_reload_city() -> Cohort.Sim:
	return StrategicReload.new()
