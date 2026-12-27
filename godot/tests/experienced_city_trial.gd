extends SceneTree
## Headless only. Simulate purchases made before the player arrived, then
## separate those costs from the XP, actions and careers of the next ten days.

const Study = preload("res://tests/starting_xp_trial.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Suburbs = preload("res://scripts/suburb_index.gd")
const POLICIES := ["fresh", "mixed", "stock", "fresh_whack", "mixed_whack",
	"survivors", "fresh_hunt", "stock_routes", "stock_keep", "stock_both"]


# Isolate the individual planner's lone-hostile pursuit in distant suburbs.
class Hunt extends "res://scripts/strategic.gd":
	func _survivor(s, a: Dictionary, b: Dictionary, pool: Pool, outside: Pool) -> void:
		if a.hp >= 35 and a.ap >= 30 and a.supply_goal < 0 and pool.threats.is_empty() \
				and not s.item_by_uid(a, a.equipped).is_empty():
			if a.inside and outside.threats.size() == 1 and s.barricade_strength(b) <= 4 and s._try(a, "leave"):
				s.bump("hunt_exits")
				return
			if not a.inside:
				for site: Dictionary in s.npc_local_sites(a):
					if Planner._outside_hostiles(s, site) == 1 and AI.go(s, a, site):
						s.bump("hunt_steps")
						return
		super._survivor(s, a, b, pool, outside)


class TracePlanner extends Study.Planner:
	var patrol := false
	var next_visit := {}

	func _service_revive_point(s, a: Dictionary, here: Dictionary) -> bool:
		if not s.has_skill(a, "lab_experience") or s.item_kind(a, "syringe").is_empty():
			return super._service_revive_point(s, a, here)
		s.bump("service_checks")
		if a.ap < 12:
			s.bump("low_ap")
		else:
			var marker := false
			var waiter := false
			for b in s.npc_local_sites(a):
				if not b.revive_point: continue
				marker = true
				for z in s.npc_seen_occupants(a, b):
					if not z.human and not z.down and z.wants_revive: waiter = true
			if not marker: s.bump("no_local_marker")
			elif not waiter: s.bump("no_visible_waiter")
			else: s.bump("visible_waiter")
		var acted := super._service_revive_point(s, a, here)
		if acted: s.bump("service_steps")
		if acted or not patrol: return acted
		return _visit(s, a, here)

	# Walk to a remembered location even without seeing a patient. Never read
	# remote population, graffiti, inventory or DNA when choosing a destination.
	func _visit(s, a: Dictionary, here: Dictionary) -> bool:
		if a.ap < 22 or a.hp < 35 or s.minute < next_visit.get(a.id, 0) \
				or s.item_kind(a, "dna_extractor").is_empty(): return false
		var best: Dictionary = {}
		var distance := 7
		for id in a.get("npc_known_markers", []):
			var site: Dictionary = s.blocks[id]
			var d: int = s.scent_distance(a, site)
			if d < distance:
				best = site
				distance = d
		if best.is_empty(): return false
		if distance == 0 and not a.inside:
			next_visit[a.id] = s.minute + 720
			return false
		if distance <= 1 and _outside_hostiles(s, best) > 1: return false
		var moved: bool = s._try(a, "leave") if distance == 0 else AI.go(s, a, best)
		if moved: s.bump("patrol_steps")
		else: next_visit[a.id] = s.minute + 120
		return moved


class Trial extends Study.Trial:
	var tiers := {}
	var opening := {}
	var costs := {}
	var opening_buys := 0
	var weapons := {}
	var fighters := {}
	var whack := false
	var keep_scanner := false
	var last_hit := {}
	var used_kit := {}
	var farmers := {}

	func setup(policy: String) -> String:
		whack = policy.ends_with("_whack")
		keep_scanner = policy in ["stock_keep", "stock_both"]
		npc_planner = TracePlanner.new()
		npc_planner.patrol = policy in ["stock_routes", "stock_both"]
		_reset_npc_runtime()
		prepare("specialists_syringe" if policy.begins_with("stock") else "control")
		for human in [true, false]:
			var ids := []
			for a: Dictionary in actors:
				if a.id > 0 and a.original_human == human: ids.append(a.id)
			var side := "human" if human else "zombie"
			var stream := abstract_rng(0, clock_step, "experience_" + side)
			for end in range(ids.size() - 1, 0, -1):
				var pick := stream.randi_range(0, end)
				var tmp: int = ids[pick]
				ids[pick] = ids[end]
				ids[end] = tmp
			for i in ids.size():
				var a: Dictionary = actors[ids[i]]
				var count := 0
				if policy.begins_with("mixed") or (policy == "survivors" and human):
					if i < ids.size() / 4: count = 8
					elif i < ids.size() / 2: count = 3
				var group := side + str(count)
				tiers[a.id] = group
				opening[group] = opening.get(group, 0) + 1
				for purchase in count:
					var skill := Study.Progression.target_skill(a, level(a),
						Study.Planner.Supplies.weapon_track(self, a) if human else "",
						human and Study.Planner._clinician(self, a))
					if skill.is_empty(): return "No skill for %s after %d purchases" % [a.job, purchase]
					var price := skill_cost(a, skill)
					a.xp += price
					records[a.id].initial_xp += price
					costs[group] = costs.get(group, 0) + price
					var error := learn(skill, a.id)
					if not error.is_empty(): return error
					# Include historical purchases in the existing audit. No opening
					# turn, movement, AP, cooldown, new item or simulated clock time.
					a.npc_purchases += 1
					metrics.npc_actions += 1
					opening_buys += 1
				if count > 0 and (level(a) != count + 1 or a.xp != 0): return "Invalid opening"
		return ""

	func supply_needed_by(a: Dictionary, kind: String) -> bool:
		if keep_scanner and kind == "dna_extractor" and has_skill(a, "necro_employment"): return true
		return super.supply_needed_by(a, kind)

	func _try(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> bool:
		# Replace only a repeat attack on a zombie this NPC recently hurt.
		# The ordinary planner handles threats, first aid and retreat first.
		if whack and command == "attack" and a.human and a.id > 0 and a.id % 4 == 0 and target_id > 0:
			var hit: Vector2i = last_hit.get(a.id, Vector2i(-1, -1))
			if hit.x == target_id and minute - hit.y <= 3 and a.hp >= 35 and a.ap >= 12 \
					and not a.infected and not actors[target_id].human and not current_block(a).revive_point \
					and actors[target_id].hp < max_hp(actors[target_id]) and super._try(a, "heal", target_id):
				bump("whack_heals")
				if used_kit.get(a.id) == target_id: bump("repeat_heals")
				used_kit[a.id] = target_id
				farmers[a.id] = true
				last_hit.erase(a.id)
				return true
		return super._try(a, command, target_id, data)

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		var attack: bool = a.id > 0 and a.human and command == "attack"
		var item := ""
		var before: int = a.xp
		if a.id > 0 and a.human and command == "drop" and item_by_uid(a, data.uid).kind == "dna_extractor":
			bump("scanner_drops")
		if attack:
			item = "unarmed" if data.get("unarmed", false) else weapon_for_action(a, data).get("kind", "unarmed")
			if not weapons.has(item): weapons[item] = [0, 0, 0, 0]
			weapons[item][0] += 1
			fighters[a.id] = true
			bump("indoor_attacks" if a.inside else "street_attacks")
			if not npc_in_detail(a): bump("collective_attacks")
		if a.id > 0 and a.human and command == "extract" and actors[target_id].wants_revive:
			bump("waiter_scans")
			if current_block(a).revive_point: bump("marker_scans")
		super.execute(a, command, target_id, data)
		if attack and a.xp > before:
			weapons[item][1] += 1
			weapons[item][2] += a.xp - before
			if actors[target_id].down: weapons[item][3] += 1
			elif whack: last_hit[a.id] = Vector2i(target_id, minute)

	func report(index: Suburbs, day: int) -> Dictionary:
		var row := sample(index, day)
		row.erase("starter_rows")
		row.actions -= opening_buys
		row.opening = opening
		row.costs = costs
		row.weapons = weapons
		row.fighters = fighters.size()
		row.farmers = farmers.size()
		row.cohorts = {}
		row.known_markers = 0
		row.local_markers = 0
		row.local_waiters = 0
		row.same_waiters = 0
		row.armed_scanners = 0
		for a: Dictionary in actors:
			if a.id == 0: continue
			var group: String = tiers[a.id]
			if not row.cohorts.has(group):
				row.cohorts[group] = {"standing":0, "dormant":0, "earned":0, "deaths":0,
					"builders":0, "lab":0, "injections":0, "active":0}
			var r: Dictionary = records[a.id]
			var stats: Dictionary = row.cohorts[group]
			stats.earned += r.earned_xp
			stats.deaths += int(r.deaths > 0)
			stats.active += int(r.actions > 0)
			stats.dormant += int(a.dormant)
			stats.injections += r.revives_performed
			if a.down: continue
			stats.standing += int(a.human == a.original_human)
			if not a.human: continue
			stats.builders += int(has_skill(a, "construction"))
			if not has_skill(a, "lab_experience"): continue
			stats.lab += 1
			if item_kind(a, "syringe").is_empty(): continue
			if not item_kind(a, "dna_extractor").is_empty(): row.armed_scanners += 1
			if not a.npc_known_markers.is_empty(): row.known_markers += 1
			var marker := false
			var waiter := false
			var same := false
			for b in npc_local_sites(a):
				if not b.revive_point: continue
				marker = true
				for z in npc_seen_occupants(a, b):
					if z.human or z.down or not z.wants_revive: continue
					waiter = true
					if nearby(a, z): same = true
			row.local_markers += int(marker)
			row.local_waiters += int(waiter)
			row.same_waiters += int(same)
		return row


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 4 or args[0] not in ["HYBRID", "LEGACY"] or args[2] not in POLICIES or int(args[3]) < 1:
		push_error("Expected MODE SEED POLICY DAYS")
		quit(2)
		return
	var s := Trial.new()
	if args[2] == "fresh_hunt": s.strategic = Hunt.new()
	s.configure_simulation_levels(Levels.Mode.HYBRID if args[0] == "HYBRID" else Levels.Mode.LEGACY)
	var error := s.start(int(args[1]), "Private", {"mode":"malton", "survivors":2000, "zombies":2000})
	var initial := str(s.rng.state)
	if error.is_empty(): error = s.setup(args[2])
	var file := FileAccess.open("user://trial.jsonl", FileAccess.WRITE)
	if file == null or not error.is_empty() or initial != str(s.rng.state):
		push_error("Opening error " + error)
		quit(1)
		return
	var index := Suburbs.new()
	index.rebuild(s)
	print(args, s.opening, s.costs)
	for day in range(1, int(args[3]) + 1):
		s.advance_steps(s.DAY_STEPS)
		var errors := s.audit()
		errors.append_array(s.population_errors())
		if not errors.is_empty():
			push_error(str(errors))
			quit(1)
			return
		var row := s.report(index, day)
		row.merge({"mode":args[0], "seed":int(args[1]), "policy":args[2], "opening_rng":initial})
		file.store_line(JSON.stringify(row))
		file.flush()
		print(args, " day ", day, " builders ", row.constructors, " seeking ", row.seeking)
	file.close()
	quit(0)
