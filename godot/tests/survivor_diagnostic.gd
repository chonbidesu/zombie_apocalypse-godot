extends "res://tests/world_simulation_campaign.gd"
## Observe the acting side before each command, including actors later killed.
## Keep the same owner, clock, audits and final save as the original campaign.

const Progression = preload("res://scripts/npc_utility/progression.gd")

class Diagnostic extends City:
	var work := [{}, {}, {}]
	var walls := {}
	var medicine := {}

	func prepare() -> void:
		super.prepare()
		for a in actors:
			var r := records[a.id]
			r.human_xp = 0
			r.combat_xp = 0
			if not a.id or not a.human: continue
			# Follow the same deterministic opening priorities up to Construction.
			var profile := {"human":true, "job":a.job, "npc_necro_start":a.npc_necro_start,
				"human_skills":a.human_skills.duplicate()}
			r.builder_cost = 0
			for i in 8:
				var skill := Progression.target_skill(profile, profile.human_skills.size(), "", false)
				r.builder_cost += skill_cost(a, skill)
				if i == 0: r.first_cost = r.builder_cost
				if skill == "construction": break
				profile.human_skills.append(skill)
			if a.npc_necro_start: bump(medicine, "assistants")

	func bump(counts: Dictionary, key: String, n := 1) -> void:
		counts[key] = counts.get(key, 0) + n

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		var human: bool = a.id > 0 and a.human
		var wall := command in ["barricade", "break"]
		if not human and not wall:
			super.execute(a, command, target_id, data)
			return
		var b := current_block(a)
		var strength := barricade_strength(b) if wall else 0
		var source := "breach" if command == "break" else ("builder" if has_skill(a, "construction") else "pipe")
		var before: int = a.xp
		var stats: Dictionary = work[simulation_levels.level_at(b.id) if simulation_levels != null else 0]
		if human:
			bump(stats, command)
			if command == "attack":
				var weapon: String = "unarmed" if data.get("unarmed", false) else weapon_for_action(a, data).get("kind", "unarmed")
				bump(stats, "with_" + weapon)
			if command == "search" and b.type == "necrotech_lab":
				bump(medicine, "lab_search")
				if has_skill(a, "lab_experience"): bump(medicine, "trained_lab_search")
			if has_skill(a, "lab_experience"): bump(medicine, "trained_" + command)
		super.execute(a, command, target_id, data)
		if wall:
			bump(walls, source + "_attempts")
			if barricade_strength(b) != strength:
				bump(walls, source + "_success")
				if strength == 0: bump(walls, source + "_start")
				if barricade_strength(b) == 0: bump(walls, "lost")
		if human:
			var xp: int = a.xp - before
			records[a.id].human_xp += xp
			if command == "attack": records[a.id].combat_xp += xp
			bump(stats, "xp", xp)

	func sample() -> Dictionary:
		var row := super.sample()
		if row.has("error"): return row
		var cohort := {}
		var inventory := {}
		for a in actors:
			if not a.id: continue
			var r := records[a.id]
			if r.cohort == "human":
				if r.human_xp > 0: bump(cohort, "earned")
				if r.human_xp >= 100: bump(cohort, "earned100")
				if r.human_xp >= r.first_cost: bump(cohort, "first_funded")
				if r.human_skill_purchases: bump(cohort, "buyers")
				if r.human_xp >= r.builder_cost: bump(cohort, "build_funded")
				if a.npc_necro_start and r.human_xp >= r.first_cost: bump(cohort, "lab_funded")
			if not a.human or a.down: continue
			if r.cohort == "human":
				bump(cohort, "standing_xp", r.human_xp)
				bump(cohort, "standing_combat_xp", r.combat_xp)
			if a.npc_necro_start: bump(inventory, "assistants")
			if has_skill(a, "lab_experience") and not item_kind(a, "syringe").is_empty(): bump(inventory, "stocked")
			for item in a.inventory:
				if item.kind in ["dna_extractor", "syringe", "length_of_pipe", "first_aid_kit", "pistol_clip"]:
					bump(inventory, item.kind)
		row.merge({"human_actions":action_counts[0], "human_xp":xp_sources[0], "by_level":work,
			"walls":walls, "medicine":medicine, "standing_inventory":inventory, "cohort":cohort})
		return row


func create_city() -> City:
	return Diagnostic.new()
