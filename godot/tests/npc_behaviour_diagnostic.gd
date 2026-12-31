extends "res://tests/survivor_diagnostic.gd"
## All additional state belongs to the headless observer. Never add
## counters to actors, consult RNG, refresh memories or schedule extra work.

class LocalRounds extends "res://scripts/neighbourhood.gd":
	func _resolve(s, b: Dictionary, inside: Pool, outside: Pool) -> void:
		s.observe_round(inside, outside)
		super._resolve(s, b, inside, outside)


class DistrictRounds extends "res://scripts/strategic.gd":
	func _resolve(s, b: Dictionary, inside: Pool, outside: Pool) -> void:
		s.observe_round(inside, outside)
		super._resolve(s, b, inside, outside)


class Observer extends Diagnostic:
	const SPEND := {"attack":"fight", "bite":"fight", "heal":"heal", "extract":"extract",
		"move":"travel", "enter":"travel", "leave":"travel", "search":"search",
		"barricade":"barricade", "revive":"revive", "stand":"stand", "reload":"reload",
		"manufacture":"manufacture", "break":"break"}
	var groups := {}
	var patients := {}
	var treated := {}
	var lab := {}
	var revival := {}
	var first_skills := {}
	var first_steps := 0
	var defended := {}
	var reinforced := {}
	var started := {}
	var defence := {"lost_steps":0, "reinforced_steps":0, "day_holds":0}
	var cooperation := {"inside":{}, "outside":{}, "gifts":{}, "departures":{}, "care":{}}
	var follow_up := {}
	var undead := {"hunter":{}, "seeker":{}}
	# An ID can return more than once. End each episode at its next human
	# death, including deaths after reaching cover, or censor at the census.
	var episodes := []
	var opening_step: int

	func _init() -> void:
		neighbourhood = LocalRounds.new()
		strategic = DistrictRounds.new()

	func prepare() -> void:
		super.prepare()
		opening_step = clock_step
		for site in blocks:
			if site.barricade > 0: defended[site.id] = clock_step
			if site.barricade > 1: reinforced[site.id] = clock_step
		for a in actors:
			if not a.id: continue
			var r := records[a.id]
			r.merge({"since":clock_step, "full":a.ap == C.AP_CAP, "balance":a.ap, "working_until":0,
				"session":-1, "funded":"", "patient":false, "ever_funded":false})
			select_group(a)
			bump(r.group, "opening_ap", a.ap)
			funding(a)
			stock_change(a)
			if not a.human and a.wants_revive: r.wait_since = clock_step

	# Settle the previous interval at qualification, inventory and lifecycle
	# transitions. Count only standing human time, including recovery.
	func stock_change(a: Dictionary) -> void:
		if not a.id: return
		var r := records[a.id]
		if r.has("tech_since"):
			var steps: int = clock_step - r.tech_since
			bump(lab, "tech_steps", steps)
			if not r.doses: bump(lab, "empty_steps", steps)
			r.erase("tech_since")
		if not a.human or a.down or not has_skill(a, "lab_experience"): return
		r.tech_since = clock_step
		r.doses = 0
		for item in a.inventory:
			if item.kind == "syringe": r.doses += 1
		if r.doses: r.ever_stocked = true

	func form(a: Dictionary) -> String:
		if a.dormant: return "dormant"
		if a.down: return "revivifying" if a.human else "downed"
		if a.human: return "survivor"
		return "seeker" if a.wants_revive else "zombie"

	func select_group(a: Dictionary) -> void:
		var tier := simulation_levels.level_at(current_block(a).id) if simulation_levels != null else 0
		var key := "%s/%s/%s" % [a.job, SimulationLevels.Level.keys()[tier], form(a)]
		if not groups.has(key): groups[key] = {}
		var r := records[a.id]
		if r.has("group"): settle(r, clock_step)
		r.key = key
		r.group = groups[key]

	func settle(r: Dictionary, step: int) -> void:
		var dt: int = step - r.since
		if dt == 0: return
		bump(r.group, "actor_steps", dt)
		if r.full:
			bump(r.group, "cap_steps", dt)
			bump(r.group, "idle_cap_steps", maxi(0, step - maxi(r.since, r.working_until)))
		r.since = step

	func _on_active_changed(site: int, active: bool) -> void:
		super._on_active_changed(site, active)
		if records.is_empty(): return
		for id in population_registry.block_ids(site): select_group(actors[id])

	func _relocate(a: Dictionary, from: int, to: int) -> void:
		super._relocate(a, from, to)
		if a.id and not records.is_empty(): select_group(a)

	# The clock dispatches every AP boundary, even on a deadline jump. Include
	# capped actors skipped by both grant loops. Check the independent balance
	# against the resolver after every command and at each daily audit.
	func _clock_step() -> void:
		var step := clock_step + 1
		if step % NpcGate.AP_INTERVAL_STEPS == 0:
			for a: Dictionary in actors:
				if not a.id: continue
				if a.dormant and step % DAY_STEPS == 0: continue
				refill(a, step)
		super._clock_step()

	func _daily_reset(a: Dictionary, step: int, deferred_site: int = -1) -> void:
		var dormant: bool = a.id > 0 and a.dormant
		super._daily_reset(a, step, deferred_site)
		if dormant:
			if not a.dormant: select_group(a)
			refill(a, step)

	func refill(a: Dictionary, step: int) -> void:
		var r := records[a.id]
		var offered := _ap_gain(a)
		var earned := mini(offered, C.AP_CAP - a.ap)
		if earned:
			bump(r.group, "earned_ap", earned)
			r.balance += earned
			if r.balance == C.AP_CAP:
				settle(r, step)
				r.full = true
		if earned < offered: bump(r.group, "capped_ap", offered - earned)

	func _npc_turn(a: Dictionary) -> int:
		opportunity(a)
		var result := super._npc_turn(a)
		if a.human and a.xp >= 75: funding(a)
		return result

	func observe_round(inside, outside) -> void:
		for pool in [inside, outside]:
			for a in pool.available: opportunity(a)

	func opportunity(a: Dictionary) -> void:
		if a.down: return
		var r := records[a.id]
		var g: Dictionary = r.group
		if r.has("pending"):
			var counts: Dictionary = r.pending
			bump(counts, "resumed")
			if clock_step - r.at <= 3 * C.CLOCK_STEPS_PER_MINUTE: bump(counts, "prompt")
			r.erase("pending")
		if strategic.resolving:
			var side := form(a)
			if not follow_up.has(side): follow_up[side] = {}
			bump(follow_up[side], "eligible")
			if not sessions.can_depart(): bump(follow_up[side], "invited")
		if r.session < 0:
			r.session = clock_step
			bump(g, "sessions")
			bump(g, "start_ap", a.ap)
		bump(g, "eligible")
		if a.ap == C.AP_CAP: bump(g, "eligible_full")
		if not a.human:
			if not a.wants_revive:
				for id in spatial[current_block(a).id]:
					var prey: Dictionary = actors[id]
					if prey.human and not prey.down and prey.inside == a.inside:
						bump(g, "prey_contact")
						break
			return
		var contact := false
		var street := false
		var need := false
		var heal := false
		var site := current_block(a)
		for id in spatial[site.id]:
			var t: Dictionary = actors[id]
			if t.down: continue
			if not t.human and not t.wants_revive:
				if a.inside == t.inside: contact = true
				elif a.inside: street = true
			elif t.human and a.inside == t.inside and NpcPlanner.needs_first_aid(self, a, t, has_skill(a, "diagnosis")):
				need = true
				if id: patients[id] = true
				if reason(a, "heal", id).is_empty(): heal = true
		if need:
			bump(g, "first_aid_need")
			if item_kind(a, "first_aid_kit").is_empty(): bump(g, "kit_shortage")
		if heal: bump(g, "heal_opportunity")
		if contact or street:
			var ready := armed(a)
			var location := "contact_" if contact else "street_"
			bump(g, location + ("armed" if ready else "unarmed"))
			if contact and not ready and reason(a, "reload").is_empty():
				bump(g, "contact_reloadable")
		if a.ap == C.AP_CAP and (contact or heal): bump(g, "full_opportunity")
		if has_skill(a, "lab_experience"):
			if site.type == "necrotech_lab" and a.inside and reason(a, "search").is_empty():
				bump(g, "lab_search_opportunity")
			if not npc_planner.service_target(self, a).is_empty(): bump(g, "service_opportunity")

	func armed(a: Dictionary) -> bool:
		var w := weapon_for_action(a)
		if w.is_empty(): return false
		var definition: Dictionary = C.ITEMS[w.kind]
		return definition.get("damage", 0) > 0 and (not definition.has("capacity") or w.ammo > 0)

	func safe(a: Dictionary) -> bool:
		if not a.inside or a.down or current_block(a).ruin > 0: return false
		for t in occupants(current_block(a), true):
			if t.down: continue
			if (not t.human and not t.wants_revive) or (t.id == 0 and hostile_survivor(a)): return false
		return true

	func end_session(a: Dictionary, why: String) -> void:
		var r := records[a.id]
		r.erase("pending")
		r.erase("walked")
		if r.session < 0: return
		var g: Dictionary = r.group
		bump(g, "ends_" + why)
		bump(g, "session_steps", clock_step - r.session)
		bump(g, "unused_end_ap", a.ap)
		if a.human and not safe(a): bump(g, "unsafe_ends")
		if not a.inside: bump(g, "outside_ends")
		r.session = -1

	func _begin_npc_recovery(a: Dictionary) -> void:
		if a.id and not records.is_empty() and a.get("recovery_mode", "") == "":
			end_session(a, "recovery")
		super._begin_npc_recovery(a)

	func funding(a: Dictionary) -> void:
		if not a.human or a.down or a.xp < 75: return
		var r := records[a.id]
		var target := npc_planner._target_skill(self, a)
		if target == r.funded: return
		if r.funded != "": bump(r.group, "funding_changed")
		r.funded = target
		if target.is_empty(): return
		r.funded_at = clock_step
		bump(r.group, "funded")
		bump(r.group, "funded_" + target)
		if not r.ever_funded:
			bump(r.group, "people_funded")
			r.ever_funded = true

	func learn(skill: String, actor_id: int = 0) -> String:
		var a: Dictionary = actors[actor_id]
		if actor_id: funding(a)
		var result := super.learn(skill, actor_id)
		if actor_id and result.is_empty():
			var r := records[actor_id]
			settle(r, clock_step)
			r.working_until = NpcGate.ready_after_action(clock_step)
			bump(r.group, "purchases")
			if a.human and r.cohort == "human" and r.human_skill_purchases == 1:
				bump(first_skills, skill)
				first_steps += clock_step - opening_step
			if skill == "lab_experience":
				stock_change(a)
				if r.cohort == "human" and a.job == "NecroTech Lab Assistant":
					bump(lab, "qualified")
					if not r.deaths: bump(lab, "qualified_before_death")
					if r.funded == skill: bump(lab, "purchase_delay_steps", clock_step - r.funded_at)
			if r.funded == skill:
				var delay: int = clock_step - r.funded_at
				bump(r.group, "funded_bought")
				bump(r.group, "delay_steps", delay)
				r.group.max_delay_steps = maxi(r.group.get("max_delay_steps", 0), delay)
				r.funded = ""
			funding(a)
		return result

	# Observe before the resolver changes form, inventory goals or recovery.
	# These co-occurrences do not assign the cause of a death.
	func observe_loss(a: Dictionary) -> void:
		var group: Dictionary = cooperation.inside if a.inside else cooperation.outside
		var site := current_block(a)
		var friends := 0
		var threats := 0
		var support := false
		for other in occupants(site, a.inside):
			if other.down or other.id == a.id: continue
			if not other.human:
				threats += 1
			elif other.id:
				friends += 1
				if not item_kind(other, "first_aid_kit").is_empty(): support = true
		bump(group, "losses")
		bump(group, "alone" if friends == 0 else "shared")
		if threats > friends + 1: bump(group, "outnumbered")
		if support: bump(group, "near_kit")
		if npc_is_offline(a): bump(group, "offline")
		if a.ap >= 10: bump(group, "ten_ap")
		if a.infected: bump(group, "infected")
		if not item_kind(a, "first_aid_kit").is_empty(): bump(group, "has_kit")
		if site.last_pounding >= minute - 60: bump(group, "pounded")
		if a.home != site.id: bump(group, "away")
		bump(group, "last_" + a.last_action)
		bump(group, "job_" + a.get("ap_session", {}).get("primary", "none"))
		bump(group, "level_" + records[a.id].key.split("/")[1])
		if not a.inside: bump(group, "exit_" + records[a.id].get("departure", "unknown"))

	func die(a: Dictionary, penalty: int = 0) -> void:
		if a.id:
			if a.human: observe_loss(a)
			var r := records[a.id]
			bump(r.group, "deaths")
			if not a.inside: bump(r.group, "outside_deaths")
			if a.human and r.has("episode"):
				r.episode.death = clock_step
				r.erase("episode")
			if Revival.active(a) and a.ap_session.primary == "service": bump(revival, "worker_deaths")
			if r.patient: bump(r.group, "died_before_safe")
			r.patient = false
			if r.funded != "":
				bump(r.group, "funded_died")
				bump(r.group, "death_delay_steps", clock_step - r.funded_at)
				r.funded = ""
			end_session(a, "death")
		super.die(a, penalty)
		if a.id:
			select_group(a)
			var r := records[a.id]
			if a.wants_revive and not r.has("wait_since"):
				r.wait_since = clock_step
				bump(revival, "new_waits")
		stock_change(a)

	# Measure continuous spells, including time above strength one across
	# partial damage. Never close a surviving spell at a daily boundary.
	func wall_change(id: int, before: int, after: int) -> void:
		if before == after: return
		if before == 0:
			defended[id] = clock_step
			started[id] = true
		if after == 0:
			var duration: int = clock_step - defended[id]
			defence.lost_steps += duration
			if duration >= DAY_STEPS: defence.day_holds += 1
			defended.erase(id)
		if before <= 1 and after > 1: reinforced[id] = clock_step
		if before > 1 and after <= 1:
			defence.reinforced_steps += clock_step - reinforced[id]
			reinforced.erase(id)

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		if not a.id:
			super.execute(a, command, target_id, data)
			if command in ["give", "request"]: stock_change(actors[target_id])
			return
		var r := records[a.id]
		var g: Dictionary = r.group
		var xp: int = a.xp
		var price := cost(a, command, target_id, data)
		var here := current_block(a)
		var inside: bool = a.inside
		var tech: bool = a.human and has_skill(a, "lab_experience")
		var target: Dictionary = actors[target_id] if target_id >= 0 else {}
		var hp: int = target.get("hp", 0)
		var phase: String = a.get("ap_session", {}).get("secondary", "")
		var service: bool = a.has("ap_session") and a.ap_session.primary == "service"
		var infection: bool = target.get("infected", false)
		var size: int = a.inventory.size()
		var attack := command in ["attack", "bite"]
		var weapon: Dictionary = weapon_for_action(a, data) if attack and a.human and not data.get("unarmed", false) else {}
		var kind: String = weapon.get("kind", "unarmed")
		if command == "drop": bump(g, "dropped_" + item_by_uid(a, data.uid).kind)
		if command == "give" and target_id > 0: bump(cooperation.gifts, item_by_uid(a, data.uid).kind)
		if command == "heal" and target_id > 0 and target_id != a.id and target.human:
			bump(cooperation.care, "others")
			if hp <= 22 or infection: bump(cooperation.care, "urgent")
		var departure: String = a.get("ap_session", {}).get("primary", "none")
		if departure == "supply": departure = a.supply_kind
		if command == "revive" and target_id > 0: end_session(target, "injection")
		if r.full: settle(r, clock_step)
		if price: r.full = false
		if command != "wait": r.working_until = NpcGate.ready_after_action(clock_step)
		r.balance -= price
		bump(g, "commands")
		bump(g, "spent_ap", price)
		bump(g, "ap_" + SPEND.get(command, "other"), price)
		var wall: int = here.barricade
		var zombie: Dictionary = {} if a.human else undead.seeker if a.wants_revive else undead.hunter
		var side := form(a)
		if command == "search" and a.supply_kind == "length_of_pipe": bump(defence, "pipe_searches")
		super.execute(a, command, target_id, data)
		if side in ["zombie", "seeker", "downed"]:
			bump(zombie, command)
			bump(zombie, "ap", price)
			bump(zombie, "xp", a.xp - xp)
			if command == "stand": bump(zombie, "stand_ap", price)
			if command == "move":
				bump(zombie, "walk_ap", price)
				r.walked = true
			if command == "break" and wall > 0 and here.barricade == 0: bump(zombie, "breach")
			if r.has("walked") and (attack or command in ["break", "destroy_generator", "ransack", "ruin"]
					or (side == "seeker" and not a.inside and current_block(a).revive_point)):
				bump(zombie, "productive_arrivals")
				r.erase("walked")
		if strategic.resolving and not a.down and a.ap > 0:
			var key := form(a) + "/" + command
			if not follow_up.has(key): follow_up[key] = {}
			r.pending = follow_up[key]
			r.at = clock_step
			bump(r.pending, "issued")
		if wall != here.barricade: wall_change(here.id, wall, here.barricade)
		if service:
			if command == "leave":
				bump(revival, "departures")
				r.dispatched = true
			elif command == "move" and phase == "revive" and current_block(a).id == a.ap_session.goal:
				bump(revival, "arrivals")
				var view := Revival._survey(self, current_block(a))
				if view.count == 0: bump(revival, "empty")
				bump(revival, "observed", view.demand)
			elif command == "enter":
				bump(revival, "reentries")
				if safe(a): bump(revival, "safe_reentries")
			elif command == "extract": bump(revival, "samples")
			elif command == "revive": bump(revival, "delivered")
		if command in ["search", "manufacture", "stand", "revive", "give", "request", "drop"]:
			stock_change(a)
			if command in ["give", "request"]: stock_change(target)
		if command == "search" and tech and inside and here.type == "necrotech_lab":
			bump(lab, "search_ap", price)
			bump(lab, "searches")
			if a.inventory.size() > size and a.inventory.back().kind == "syringe": bump(lab, "found")
		if a.ap != r.balance: push_error("AP mismatch at action %d" % a.id)
		var earned: int = a.xp - xp
		if earned:
			bump(g, "xp", earned)
			bump(g, "xp_" + command, earned)
		if attack:
			if phase == "whack":
				bump(g, "whacks")
				bump(g, "whack_xp", earned)
				if target.down: bump(g, "whack_kills")
				elif target.hp < hp: bump(g, "whack_wounds")
			bump(g, "attacks")
			bump(g, "used_" + kind)
			if not weapon.is_empty() and C.ITEMS[kind].has("capacity"): bump(g, "shots")
			if target.hp < hp:
				bump(g, "hits")
				bump(g, "hit_" + kind)
		match command:
			"search", "manufacture", "request":
				if a.inventory.size() > size:
					var item: Dictionary = a.inventory.back()
					var source := "found_" if command == "search" else ("made_" if command == "manufacture" else "received_")
					if C.ITEMS[item.kind].get("damage", 0) > 0:
						bump(g, "weapons_acquired")
						bump(g, source + item.kind)
						bump(g, "rounds_acquired", item.ammo)
					elif item.kind in ["pistol_clip", "shotgun_shell", "dna_extractor", "syringe", "first_aid_kit"]:
						bump(g, source + item.kind)
			"equip":
				if a.equipped >= 0: bump(g, "equipped_" + weapon_for_action(a).kind)
			"reload": bump(g, "reloads")
			"heal":
				bump(g, "heals")
				if size - a.inventory.size() != 1: push_error("Missing kit consumption")
				if infection: bump(g, "cures")
				if target.human:
					bump(g, "self_care" if target_id == a.id else "survivor_care")
					if target_id and (infection or hp <= max_hp(target) - 8):
						patients[target_id] = true
						treated[target_id] = true
				else:
					bump(g, "zombie_care")
					bump(g, "zombie_heal_xp", earned)
					if phase == "fak": bump(g, "followup_kits")
				if target.hp > hp: bump(g, "hp_restored", target.hp - hp)
			"revive":
				bump(g, "injections")
				bump(g, "syringes_consumed")
				if here.revive_point: bump(g, "marker_injections")
				if target_id > 0:
					select_group(target)
					var patient := records[target_id]
					patient.patient = true
					patient.episode = {"injection":clock_step}
					episodes.append(patient.episode)
					if patient.has("wait_since"):
						bump(revival, "waits_served")
						bump(revival, "wait_steps", clock_step - patient.wait_since)
						patient.erase("wait_since")
					r.injector = true
			"stand":
				select_group(a)
				if a.human and r.has("episode"):
					r.episode.stand = clock_step
					bump(r.group, "patient_stands")
		if command in ["move", "enter", "leave", "stand"]:
			var there := current_block(a)
			if a.human and not a.inside and (inside or command == "stand"):
				r.departure = "stand" if command == "stand" else departure
				bump(cooperation.departures, r.departure)
			elif a.inside: r.erase("departure")
			if tech and inside and not a.inside: bump(g, "tech_departures")
			if tech and not inside and a.inside: bump(r.group, "tech_entries")
			if tech and here.type == "necrotech_lab" and inside and (here != there or not a.inside):
				bump(g, "tech_lab_departures")
			if tech and there.type == "necrotech_lab" and a.inside and (here != there or not inside):
				bump(r.group, "tech_lab_arrivals")
			if there.revive_point and not a.inside and not a.down:
				if tech:
					bump(r.group, "tech_marker_arrivals")
					r.visited_marker = true
				if not a.human and a.wants_revive: bump(r.group, "seeker_marker_arrivals")
		if r.patient and safe(a):
			bump(r.group, "patient_safe")
			r.episode.safe = clock_step
			r.patient = false
		if a.human and a.xp >= 75: funding(a)

	func census(a: Dictionary, g: Dictionary) -> void:
		var r := records[a.id]
		bump(g, "actors")
		bump(g, "unused_ap", a.ap)
		if r.session >= 0: bump(g, "open_sessions")
		if r.patient: bump(g, "awaiting_safety")
		if r.funded != "":
			bump(g, "funded_waiting")
			bump(g, "waiting_steps", clock_step - r.funded_at)
		if a.ap == C.AP_CAP: bump(g, "at_cap")
		for key in ["clinics", "markers"]:
			var count: int = a.get("npc_known_" + key, []).size()
			if count:
				bump(g, "knows_" + key)
				bump(g, "known_" + key, count)
		if current_block(a).revive_point and not a.inside: bump(g, "at_marker")
		if a.human and has_skill(a, "lab_experience"): bump(g, "technicians")
		if armed(a): bump(g, "armed")
		for item in a.inventory:
			if C.ITEMS[item.kind].get("damage", 0) > 0:
				bump(g, "weapons")
				bump(g, "loaded_rounds", item.ammo)
				if item.uid == a.equipped: bump(g, "equipped")
			elif item.kind in ["dna_extractor", "syringe", "pistol_clip", "shotgun_shell"]:
				bump(g, "retained_" + item.kind)

	func sample() -> Dictionary:
		var row := super.sample()
		if row.has("error"): return row
		var stock := {}
		var training := {"first_skills":first_skills.duplicate(), "first_steps":first_steps,
			"unspent":0, "builders":0, "funded":0}
		var shelters := {}
		var covered := {}
		var districts := {}
		var funnel := revival.duplicate()
		for episode in episodes:
			if not episode.has("stand"): continue
			bump(funnel, "stand_steps", episode.stand - episode.injection)
			if episode.has("death"): bump(funnel, "redied")
			else: bump(funnel, "still_standing")
			if episode.stand + DAY_STEPS <= clock_step:
				bump(funnel, "followed_day")
				if not episode.has("death") or episode.death > episode.stand + DAY_STEPS:
					bump(funnel, "survived_day")
		for a in actors:
			if not a.id: continue
			var r := records[a.id]
			if a.human and not a.down:
				training.unspent += a.xp
				if a.xp >= 75 and npc_planner._target_skill(self, a) != "": training.funded += 1
				if a.inside: bump_occupancy(shelters, current_block(a).id)
				if has_skill(a, "construction"):
					districts[regions.by_site[current_block(a).id]] = true
					training.builders += 1
					if a.inside: covered[current_block(a).id] = true
			if r.cohort == "human" and a.job == "NecroTech Lab Assistant":
				bump(stock, "starters")
				if not item_kind(a, "dna_extractor").is_empty(): bump(stock, "scanner_carriers")
				if a.human and not a.down: bump(stock, "standing_assistants")
			if r.has("tech_since"):
				stock_change(a)
				bump(stock, "standing_techs")
				bump(stock, "syringes", r.doses)
				if r.doses >= 3: bump(stock, "at_least_three")
				if r.doses >= 8: bump(stock, "at_least_eight")
			for key in ["ever_stocked", "dispatched", "visited_marker", "injector"]:
				if r.has(key): bump(funnel, key)
			if r.has("wait_since"):
				bump(funnel, "waiting")
				bump(funnel, "pending_steps", clock_step - r.wait_since)
			if a.ap != r.balance: return {"error":"AP ledger mismatch %d" % a.id}
			settle(r, clock_step)
		var snapshot := groups.duplicate(true)
		for a in actors:
			if a.id: census(a, snapshot[records[a.id].key])
		var elapsed := 0
		for key in snapshot:
			var g: Dictionary = snapshot[key]
			var steps: int = g.get("actor_steps", 0)
			elapsed += steps
			if g.get("spent_ap", 0): g.xp_per_ap = float(g.get("xp", 0)) / g.spent_ap
			if steps and key.ends_with("/survivor"):
				g.xp_per_survivor_day = float(g.get("xp", 0)) * DAY_STEPS / steps
		if elapsed != (actors.size() - 1) * (clock_step - opening_step): return {"error":"Exposure mismatch"}
		row.behaviour = snapshot
		training.shelters = shelters.size()
		training.covered = covered.size()
		row.training = training
		var d := defence.duplicate()
		d.unique_sites = started.size()
		d.open_steps = 0
		d.builder_suburbs = districts.size()
		d.sharing = 0
		d.held_walls = 0
		for n in shelters.values():
			if n > 1: d.sharing += n
		for id in defended:
			var age: int = clock_step - defended[id]
			d.open_steps += age
			if age >= DAY_STEPS: d.day_holds += 1
			if shelters.has(id): d.held_walls += 1
		for since in reinforced.values(): d.reinforced_steps += clock_step - since
		row.defence = d
		row.cooperation = cooperation.duplicate(true)
		row.follow_up = follow_up.duplicate(true)
		row.undead = undead.duplicate(true)
		stock.merge(lab)
		row.necrotech = stock
		row.revival = funnel
		row.observed_patients = patients.size()
		row.treated_patients = treated.size()
		return row

	func bump_occupancy(shelters: Dictionary, id: int) -> void:
		shelters[id] = shelters.get(id, 0) + 1


func create_city() -> City:
	return Observer.new()
