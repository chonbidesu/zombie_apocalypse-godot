extends SceneTree
## Headless experiment only. No changes to world generation or saved games.

const Cohort = preload("res://tests/balance_cohort_runs.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Suburbs = preload("res://scripts/suburb_index.gd")
const Planner = preload("res://scripts/npc_utility/planner.gd")
const Progression = preload("res://scripts/npc_utility/progression.gd")
const POLICIES := ["control", "random100", "random200", "specialists", "specialists_syringe", "priority"]


# Counterfactual with no free experience. Preserve starting medical priorities.
class BuilderFirst extends Planner:
	func _target_skill(s, a: Dictionary) -> String:
		if a.human and not a.npc_necro_start and not s.has_skill(a, "construction"):
			return "construction" if s.skill_reason(a, "construction").is_empty() else ""
		return super._target_skill(s, a)


class Trial extends Cohort.Trial:
	var events := {}
	var repaired := {}
	var first_ruined := {}
	var linked := {}
	var prior_links := {}
	var grants := 0
	var grant_xp := 0

	func prepare(policy: String) -> void:
		var ids := []
		for a: Dictionary in actors:
			if a.id > 0 and a.original_human: ids.append(a.id)
		var stream := abstract_rng(0, clock_step, "starting_xp")
		for end in range(ids.size() - 1, 0, -1):
			var pick := stream.randi_range(0, end)
			var tmp: int = ids[pick]
			ids[pick] = ids[end]
			ids[end] = tmp
		if policy == "priority":
			npc_planner = BuilderFirst.new()
			_reset_npc_runtime()
		for i in ids.size():
			var a: Dictionary = actors[ids[i]]
			if policy in ["specialists", "specialists_syringe"] and a.job in ["Scout", "NecroTech Lab Assistant"]:
				a.xp = skill_cost(a, "construction" if a.job == "Scout" else "lab_experience")
				if policy == "specialists_syringe" and a.npc_necro_start: give_item(a, "syringe")
			elif policy.begins_with("random") and i < ids.size() / 4:
				a.xp = 100 if policy == "random100" else 200
			if a.xp > 0: grants += 1
			grant_xp += a.xp
		start_tracking()
		for a: Dictionary in actors:
			var r: Dictionary = records[a.id]
			r.human_xp = 0
			r.peak_human = a.xp
			r.pre_death = 0
			r.last_loss = -1
			r.build_at = -1
			r.lab_at = -1
			r.first_skill = ""
			r.human_spent = 0
			if a.id > 0 and a.original_human:
				r.route_cost = route_cost(a, policy)

	func route_cost(a: Dictionary, policy: String) -> int:
		if policy == "priority" and not a.npc_necro_start: return skill_cost(a, "construction")
		# The weapon track and clinic choice branch after the human core.
		var profile := {"human":true, "job":a.job, "human_skills":a.human_skills.duplicate(),
			"npc_necro_start":a.npc_necro_start}
		var total := 0
		for i in 8:
			var skill := Progression.target_skill(profile, profile.human_skills.size(), "", false)
			total += skill_cost(a, skill)
			if skill == "construction": return total
			profile.human_skills.append(skill)
		return -1

	func bump(key: String) -> void:
		events[key] = events.get(key, 0) + 1

	func die(a: Dictionary, penalty: int = 0) -> void:
		# The cohort harness normally removes the player from targeting. This
		# benchmark keeps the Stage 7 Private, whose death also increments metrics.
		if a.id == 0 and not records.is_empty(): records[0].deaths += 1
		if a.id > 0 and a.human and not records.is_empty():
			records[a.id].last_loss = minute
			if a.original_human: bump("human_losses")
		super.die(a, penalty)

	func learn(skill: String, actor_id: int = 0) -> String:
		var error := super.learn(skill, actor_id)
		if actor_id > 0 and error.is_empty():
			var r: Dictionary = records[actor_id]
			if skill == "construction": r.build_at = minute
			if skill == "lab_experience": r.lab_at = minute
			if actors[actor_id].human:
				if r.first_skill == "": r.first_skill = skill
				r.human_spent += skill_cost(actors[actor_id], skill)
		return error

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		if records.is_empty():
			super.execute(a, command, target_id, data)
			return
		var human: bool = a.human
		var before: int = a.xp
		var alive: bool = records[a.id].deaths == 0
		if command == "repair":
			var b := current_block(a)
			if b.ruin >= 3:
				repaired[b.id] = true
				bump("ruin_repairs")
				events.repair_ap = events.get("repair_ap", 0) + repair_cost(b)
			else: bump("room_repairs")
		if command == "ruin": first_ruined[current_block(a).id] = true
		if command == "search" and a.supply_kind == "syringe": bump("syringe_searches")
		if command == "revive" and target_id > 0:
			if actors[target_id].original_human: bump("human_injections")
			if current_block(a).revive_point: bump("marker_injections")
		super.execute(a, command, target_id, data)
		if a.id <= 0 or not human: return
		if command == "barricade" and has_skill(a, "construction"): bump("builder_attempts")
		var r: Dictionary = records[a.id]
		r.human_xp += a.xp - before
		r.peak_human = maxi(r.peak_human, a.xp)
		if alive: r.pre_death += a.xp - before

	func sample(index: Suburbs, day: int) -> Dictionary:
		index.reindex(spatial)
		var row := {"day":day, "rng":str(rng.state), "actions":metrics.npc_actions,
			"queue":0, "at_marker":0, "lost_3d":0, "injections":metrics.revivals,
			"stocked_techs":0, "events":events, "skills":learned_skills, "income":xp_sources[0],
			"commands":action_counts[0], "ever_ruined":first_ruined.size(), "ever_repaired":repaired.size(),
			"links":0, "repeat_links":0, "link_suburbs":0, "staffed_ruins":0, "starter_rows":[]}
		var sums := ["survivors_inside", "survivors_outside", "constructors", "equipped_constructors",
			"running_constructors", "technicians", "revival_capacity", "ransackers", "ruins",
			"held_safehouses", "vsb_entries", "heavy", "connected_refuges", "seeking"]
		for key in sums: row[key] = 0
		for id in index.regions.size():
			var region := index.statistics(self, id)
			for key in sums: row[key] += region[key]
			if region.equipped_constructors > 0: row.staffed_ruins += region.ruins
		var suburbs := {}
		var active := {}
		for b: Dictionary in blocks:
			if b.npc_entry < 0 or b.ruin > 0 or b.barricade <= 4: continue
			if barricade_strength(blocks[b.npc_entry]) != 10 or not index._linked(self, b): continue
			if index._hostiles(self, b.id, true) or population_registry.ids_at(b.id, PopulationRegistry.State.SURVIVOR_INSIDE).is_empty(): continue
			var key := Vector2i(b.id, b.npc_entry)
			active[key] = true
			suburbs[index.by_site[b.id]] = true
			linked[key] = true
			if prior_links.has(key): row.repeat_links += 1
		row.links = active.size()
		row.ever_links = linked.size()
		row.link_suburbs = suburbs.size()
		prior_links = active
		for a: Dictionary in actors:
			if a.id == 0: continue
			var r: Dictionary = records[a.id]
			if a.human and not a.down and has_skill(a, "lab_experience") and not item_kind(a, "syringe").is_empty(): row.stocked_techs += 1
			if not a.original_human: continue
			if not a.human:
				if r.last_loss >= 0 and minute - r.last_loss >= 4320: row.lost_3d += 1
				if not a.down and a.wants_revive:
					row.queue += 1
					if current_block(a).revive_point: row.at_marker += 1
			row.starter_rows.append([a.id, a.job, r.initial_xp, r.human_xp, r.pre_death, r.peak_human,
				r.human_spent, r.route_cost, r.first_skill, r.build_at, r.lab_at, r.deaths,
				r.first_death_minute, int(a.human and not a.down), r.revives_received])
		return row


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or args[0] not in ["HYBRID", "LEGACY"] or not args[1].is_valid_int() \
			or args[2] not in POLICIES or int(args[3]) < 1:
		push_error("Expected MODE SEED POLICY DAYS")
		quit(2)
		return
	var s := Trial.new()
	s.configure_simulation_levels(Levels.Mode.HYBRID if args[0] == "HYBRID" else Levels.Mode.LEGACY)
	var error := s.start(int(args[1]), "Private", {"mode":"malton", "survivors":2000, "zombies":2000})
	if not error.is_empty():
		push_error(error)
		quit(1)
		return
	var opening := str(s.rng.state)
	s.prepare(args[2])
	var index := Suburbs.new()
	index.rebuild(s)
	var file := FileAccess.open("user://trial.jsonl", FileAccess.WRITE)
	if file == null:
		push_error("Cannot create trial output, error %d" % FileAccess.get_open_error())
		quit(1)
		return
	for day in range(1, int(args[3]) + 1):
		s.advance_steps(s.DAY_STEPS)
		var errors := s.audit()
		errors.append_array(s.population_errors())
		if not errors.is_empty():
			push_error(str(errors))
			quit(1)
			return
		var row := s.sample(index, day)
		row.merge({"mode":args[0], "seed":int(args[1]), "policy":args[2], "opening_rng":opening,
			"grants":s.grants, "grant_xp":s.grant_xp})
		file.store_line(JSON.stringify(row))
		file.flush()
		print(args, " day ", day, " builders ", row.constructors, " seeking ", row.seeking)
	file.close()
	quit(0)
