extends "res://tests/world_simulation_baseline.gd"
## Exclusive elapsed scopes for the Stage 10 workloads. Every override calls
## its original implementation once. All observer state stays off the city.

const Neighbourhood = preload("res://scripts/neighbourhood.gd")
const Strategic = preload("res://scripts/strategic.gd")
const Sessions = preload("res://scripts/npc_utility/ap_session.gd")
const Census = preload("res://tests/npc_s0_campaign_observer.gd")
var census := Census.new()
var opening_coverage := {}

class LocalMeter extends Neighbourhood:
	func tick(s) -> void:
		s.enter("local/scheduling")
		super.tick(s)
		s.leave()

	func resolve_block(s, site: int, invited: Dictionary = {}) -> int:
		var prior: String = s.work_level
		s.work_level = "local"
		var before := rounds
		s.enter("local/block_preparation_and_followup")
		var delay := super.resolve_block(s, site, invited)
		s.leave()
		s.bump(s.work, "local/block_calls")
		s.bump(s.work, "local/invited_calls", int(not invited.is_empty()))
		s.bump(s.work, "local/no_round", int(rounds == before))
		s.work_level = prior
		return delay

	func _resolve(s, b: Dictionary, inside: Pool, outside: Pool) -> void:
		s.observe_pools(inside, outside)
		s.enter("local/decision_and_resolution")
		super._resolve(s, b, inside, outside)
		s.leave()


class DistantMeter extends Strategic:
	func tick(s) -> void:
		s.enter("far/scheduling")
		super.tick(s)
		s.leave()

	func resolve_block(s, site: int, invited: Dictionary = {}) -> int:
		var prior: String = s.work_level
		s.work_level = "far"
		var before := rounds
		s.enter("far/block_preparation_and_followup")
		var delay := super.resolve_block(s, site, invited)
		s.leave()
		s.bump(s.work, "far/block_calls")
		s.bump(s.work, "far/invited_calls", int(not invited.is_empty()))
		s.bump(s.work, "far/no_round", int(rounds == before))
		s.work_level = prior
		return delay

	func _resolve(s, b: Dictionary, inside: Pool, outside: Pool) -> void:
		s.observe_pools(inside, outside)
		s.enter("far/decision_and_resolution")
		super._resolve(s, b, inside, outside)
		s.leave()


class SessionMeter extends Sessions:
	func tick(s) -> void:
		s.enter("sessions/dispatch")
		super.tick(s)
		s.leave()

	func begin(s, a: Dictionary) -> void:
		s.enter(s.work_level + "/session_begin")
		super.begin(s, a)
		s.leave()

	func plan(s, a: Dictionary, primary: String, goal: int, secondary: String, safe_site: int,
			action_ap: int, travel_ap: int, return_ap: int, emergency_ap: int, target := -1) -> void:
		s.enter(s.work_level + "/session_plan")
		super.plan(s, a, primary, goal, secondary, safe_site, action_ap, travel_ap, return_ap, emergency_ap, target)
		s.leave()

	func committed(s, a: Dictionary, command: String, price: int) -> void:
		s.enter(s.work_level + "/session_commit")
		super.committed(s, a, command, price)
		s.leave()


class Meter extends Sim:
	var enabled := false
	var work_level := "other"
	var stack: Array[String] = []
	var stamp := 0
	var exclusive_us := {}
	var work := {}
	var outcomes := {}
	var routes := {}
	var rejections := {}
	var last_paid := {}
	var last_contact := {}
	var trips := {}
	var trip_counts := {}
	var trip_samples := {}
	var attempt := ""

	func _init() -> void:
		neighbourhood = LocalMeter.new()
		strategic = DistantMeter.new()
		sessions = SessionMeter.new()

	func bump(counts: Dictionary, key: String, n := 1) -> void:
		counts[key] = counts.get(key, 0) + n

	func enter(scope: String) -> void:
		if not stack.is_empty(): bump(exclusive_us, stack.back(), Time.get_ticks_usec() - stamp)
		stack.append(scope)
		stamp = Time.get_ticks_usec()

	func leave() -> void:
		var elapsed := Time.get_ticks_usec() - stamp
		bump(exclusive_us, stack.pop_back(), elapsed)
		stamp = Time.get_ticks_usec()

	func compartment(a: Dictionary) -> String:
		return "inside" if a.inside else "outside"

	func bucket(a: Dictionary) -> String:
		var side := "human" if a.human else ("seeker" if a.wants_revive else "hunter")
		return work_level + "/" + compartment(a) + "/" + side

	func _collective_work() -> void:
		enter("collective/dispatch")
		super._collective_work()
		leave()

	func _npc_turn(a: Dictionary) -> int:
		var prior := work_level
		work_level = "active"
		enter("active/observation")
		bump(work, bucket(a) + "/eligible")
		for id in spatial[current_block(a).id]:
			var other: Dictionary = actors[id]
			if other.inside == a.inside and hostile(a, other):
				contact(a)
				break
		leave()
		enter("active/decision_and_resolution")
		var rest_ap := super._npc_turn(a)
		leave()
		work_level = prior
		return rest_ap

	func hostile(a: Dictionary, other: Dictionary) -> bool:
		return not a.down and not a.wants_revive and not other.down and a.human != other.human and not other.wants_revive

	func contact(a: Dictionary) -> void:
		var key := bucket(a)
		bump(work, key + "/contact")
		if not last_contact.has(a.id):
			bump(work, key + "/first_observed_contact")
		else:
			bump(work, key + "/steps_between_contacts", clock_step - last_contact[a.id])
		last_contact[a.id] = clock_step

	func observe_pools(inside, outside) -> void:
		enter(work_level + "/observation")
		for pool in [inside, outside]:
			var key := work_level + ("/inside" if pool == inside else "/outside")
			bump(work, key + "/pool_people", pool.people.size())
			bump(work, key + "/not_available", pool.people.size() - pool.available.size())
			bump(work, key + "/single_worker_pools", int(pool.available.size() == 1))
			for a: Dictionary in pool.available:
				bump(work, bucket(a) + "/eligible")
				if not a.down and not a.wants_revive and (
						(a.human and not pool.threats.is_empty()) or (not a.human and not pool.humans.is_empty())):
					contact(a)
		leave()

	func query_route(from_id: int, to_id: int) -> PackedInt64Array:
		if not enabled: return super.query_route(from_id, to_id)
		enter(work_level + "/routing")
		var searches: int = route_cache.searches
		var path := super.query_route(from_id, to_id)
		leave()
		bump(routes, work_level + "/requests")
		bump(routes, work_level + "/astar", route_cache.searches - searches)
		bump(routes, work_level + "/empty", int(path.is_empty()))
		return path

	func _try(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> bool:
		if not enabled: return super._try(a, command, target_id, data)
		var prior := attempt
		var key := bucket(a) + "/" + command
		attempt = key
		bump(work, key + "/attempt")
		var accepted := super._try(a, command, target_id, data)
		bump(work, key + ("/accepted" if accepted else "/rejected"))
		attempt = prior
		return accepted

	func reason(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {},
			context_only: bool = false, known_cost: int = -1) -> String:
		if not enabled or not a.id: return super.reason(a, command, target_id, data, context_only, known_cost)
		enter(work_level + "/eligibility")
		var result := super.reason(a, command, target_id, data, context_only, known_cost)
		leave()
		if not context_only and known_cost >= 0 and not attempt.is_empty():
			bump(work, attempt + "/validated")
			if not result.is_empty(): bump(rejections, attempt + "/" + result)
		return result

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		if not enabled or not a.id:
			super.execute(a, command, target_id, data)
			return
		enter(work_level + "/observation")
		var origin_bucket := bucket(a)
		var key := origin_bucket + "/" + command
		var price := cost(a, command, target_id, data)
		var here := current_block(a)
		var stock: int = a.inventory.size()
		var strength: int = here.barricade
		var target: Dictionary = actors[target_id] if target_id >= 0 and target_id < actors.size() else {}
		var hp: int = target.get("hp", 0)
		var goal: int = a.route_goal
		var travel := command in ["move", "enter", "leave"]
		leave()
		enter(work_level + ("/movement" if travel else "/action_resolution"))
		super.execute(a, command, target_id, data)
		leave()
		enter(work_level + "/observation")
		bump(outcomes, key + "/executed")
		if price > 0:
			bump(outcomes, key + "/ap", price)
			last_paid[a.id] = clock_step
		match command:
			"search": bump(outcomes, key + "/find", int(a.inventory.size() > stock))
			"attack", "bite": bump(outcomes, key + "/hp_reduced", int(target.get("hp", 0) < hp))
			"heal": bump(outcomes, key + "/hp_restored", int(target.get("hp", 0) > hp))
			"break":
				bump(outcomes, key + "/wall_reduced", int(here.barricade < strength))
				bump(outcomes, key + "/breach", int(strength > 0 and here.barricade == 0))
			"revive": bump(outcomes, key + "/injection", int(target.get("human", false) and target.get("down", false)))
			"stand": bump(outcomes, key + "/stood", int(not a.down))
			"move":
				var there := current_block(a)
				bump(outcomes, key + "/relocated", int(here.id != there.id))
				if goal >= 0 and goal != here.id and here.id != there.id:
					observe_trip(a.id, origin_bucket, here.id, goal, there.id)
		leave()

	func observe_trip(id: int, origin_bucket: String, origin: int, goal: int, arrival: int) -> void:
		var record: Dictionary = trips.get(id, {})
		if record.get("goal", -1) != goal:
			if not record.is_empty(): bump(trip_counts, record.bucket + "/goal_changed")
			record = {"goal":goal, "origin":origin, "bucket":origin_bucket, "started":clock_step, "moves":0}
			trips[id] = record
			bump(trip_counts, record.bucket + "/started")
		record.moves += 1
		if arrival != goal: return
		bump(trip_counts, record.bucket + "/arrived")
		bump(trip_counts, record.bucket + "/arrived_moves", record.moves)
		bump(trip_counts, record.bucket + "/arrived_steps", clock_step - record.started)
		if not trip_samples.has(record.bucket): trip_samples[record.bucket] = []
		var sample: Array = trip_samples[record.bucket]
		if sample.size() < 12:
			sample.append({"id":id, "origin":record.origin, "goal":goal, "started":record.started,
				"arrived":clock_step, "moves":record.moves})
		trips.erase(id)

	func snapshot_work() -> Dictionary:
		var idle := {}
		for a: Dictionary in actors:
			if not a.id: continue
			var tier := Levels.Level.ACTIVE if simulation_levels == null else simulation_levels.level_at(current_block(a).id)
			work_level = ["active", "local", "far"][tier]
			var key := bucket(a)
			bump(idle, key + "/population")
			if a.dormant or a.down: continue
			bump(idle, key + "/standing")
			bump(idle, key + "/offline", int(npc_is_offline(a)))
			bump(idle, key + "/at_cap", int(a.ap == C.AP_CAP))
			if last_paid.has(a.id):
				bump(idle, key + "/steps_since_paid", clock_step - last_paid[a.id])
			else:
				bump(idle, key + "/no_paid_action_in_window")
		for record: Dictionary in trips.values():
			bump(trip_counts, record.bucket + "/open_or_abandoned")
		return idle


func create_simulation() -> Sim:
	return Meter.new()


func begin_diagnostics() -> void:
	opening_coverage = census.snapshot(sim)
	(sim as Meter).enabled = true


func diagnostics() -> Dictionary:
	var city := sim as Meter
	city.enabled = false
	assert(city.stack.is_empty())
	return {"profile": {"exclusive_us":city.exclusive_us, "work":city.work, "routes":city.routes,
		"outcomes":city.outcomes, "rejections":city.rejections, "idle":city.snapshot_work(), "trips":city.trip_counts,
		"trip_samples":city.trip_samples, "opening_coverage":opening_coverage, "closing_coverage":census.snapshot(city)}}
