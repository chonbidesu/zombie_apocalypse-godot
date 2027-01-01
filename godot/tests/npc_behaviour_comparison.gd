extends "res://tests/npc_behaviour_diagnostic.gd"
## B11. Extend the Stage 10 campaign without changing the simulation owner.
const S0Observer = preload("res://tests/npc_s0_campaign_observer.gd")

class Comparison extends Observer:
	var profile := OS.get_environment("NPC_COMPARISON_PLAYER")
	var travel := {"walks":0, "crossings":0, "stands":0, "blocked":0, "human_walks":0}
	var direction := Vector2i(1, 1)
	var zombie_buyers := 0
	var zombie_steps := 0
	var player_injections := 0
	var s0 := S0Observer.new() if OS.get_environment("NPC_S0_CAMPAIGN") == "1" else null

	func start(seed_value: int = DEFAULT_SEED, occupation: String = "Volunteer", config: Dictionary = {}) -> String:
		if profile not in ["stationary-survivor", "stationary-zombie", "moving-survivor", "moving-zombie"]:
			return "Missing or invalid comparison player"
		return super.start(seed_value, "Corpse" if profile.ends_with("zombie") else occupation, config)

	func advance_steps(steps: int) -> void:
		if not profile.begins_with("moving"):
			super.advance_steps(steps)
			return
		# One ordinary input per hour. Reflect the diagonal at city edges.
		# Accept failed inputs, deaths and changes of side without intervention.
		var hour := 60 * C.CLOCK_STEPS_PER_MINUTE
		var end := clock_step + steps
		while clock_step < end:
			var offset := (clock_step - opening_step) % hour
			if offset == 0: walk()
			super.advance_steps(mini(end - clock_step, hour - offset))

	func walk() -> void:
		var p := player()
		if p.down:
			bump(travel, "stands" if act("stand").ok else "blocked")
			return
		var from: int = regions.by_site[current_block(p).id]
		var human: bool = p.human
		if p.x + direction.x < 0 or p.x + direction.x >= width: direction.x *= -1
		if p.y + direction.y < 0 or p.y + direction.y >= height: direction.y *= -1
		if not act("move", -1, {"dx":direction.x, "dy":direction.y}).ok:
			travel.blocked += 1
			direction.x *= -1
			return
		travel.walks += 1
		if human: travel.human_walks += 1
		if regions.by_site[current_block(p).id] != from: travel.crossings += 1

	func learn(skill: String, actor_id: int = 0) -> String:
		var result := super.learn(skill, actor_id)
		if result.is_empty() and actor_id and C.SKILLS[skill].side == "zombie" and records[actor_id].zombie_skill_purchases == 1:
			zombie_buyers += 1
			zombie_steps += clock_step - opening_step
		return result

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		if s0 != null and a.id: s0.command(self, a, command)
		var doses: int = a.inventory.size() if command == "revive" else 0
		super.execute(a, command, target_id, data)
		if command == "revive":
			if target_id == 0: player_injections += 1
			if a.inventory.size() != doses - 1 or not actors[target_id].human or not actors[target_id].down:
				push_error("Injection without one dose and a revivifying patient")

	func verify(city: Cohort.Sim) -> String:
		var error := super.verify(city)
		if not error.is_empty(): return error
		for a in city.actors:
			if not a.id: continue
			var ticket: int = city.npc_schedule.due_step(a.id)
			if not a.dormant and city.npc_in_detail(a):
				if ticket != city._npc_due(a) or ticket <= city.clock_step: return "Invalid active ticket %d" % a.id
			elif ticket != -1: return "Unexpected individual ticket %d" % a.id
		return ""

	func sample() -> Dictionary:
		var r := super.sample()
		if r.has("error"): return r
		if s0 != null: r.s0 = s0.snapshot(self)
		r.profile = profile
		r.player = travel.duplicate()
		r.player.merge({"human":player().human, "down":player().down, "site":current_block(player()).id,
			"injections":player_injections})
		r.training.zombie_buyers = zombie_buyers
		r.training.zombie_steps = zombie_steps
		r.assessments = strategic.assessments
		r.strategic_rounds = strategic.rounds
		r.strategic_actions = strategic.actions
		r.local_actions = neighbourhood.actions
		r.zombie_actions = action_counts[1]
		r.zombie_xp = xp_sources[1]
		r.districts = []
		for id in regions.regions.size():
			var area := regions.statistics(self, id)
			r.districts.append([area.classification, area.survivors, area.zombie_pressure, area.held_safehouses])
		for episode in episodes:
			if not episode.has("stand") or episode.stand + 7 * DAY_STEPS > clock_step: continue
			bump(r.revival, "followed_week")
			if episode.get("death", clock_step + 1) > episode.stand + 7 * DAY_STEPS:
				bump(r.revival, "survived_week")
		# Count patients once. Hidden intent is diagnostic only. Check the actual
		# resolver separately for co-located staff, stock, AP and Brain Rot.
		for a in actors:
			if not a.id or a.human or a.down or a.dormant or not a.wants_revive: continue
			var b := current_block(a)
			if not has_skill(a, "brain_rot") or (a.inside and b.type == "necrotech_lab" and powered(b)):
				bump(r.revival, "eligible")
				if b.revive_point and not a.inside: bump(r.revival, "eligible_marker")
			for id in spatial[b.id]:
				var worker: Dictionary = actors[id]
				if id and worker.human and not worker.down and reason(worker, "revive", a.id).is_empty():
					bump(r.revival, "actionable")
					break
		return r


func create_city() -> City:
	return Comparison.new()
