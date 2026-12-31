extends RefCounted
## Owned by the live Simulation. Events schedule observations and local rounds,
## never transactions, transfers of ownership or projected outcomes.

const Event = preload("res://scripts/world_event.gd")
const Plans = preload("res://scripts/world_event_plans.gd")
const AI = preload("res://scripts/npc_ai.gd")
const Field = preload("res://scripts/npc_utility/field_work.gd")
const Levels = preload("res://scripts/simulation_levels.gd")

var sequence := 0
var events: Dictionary[int, Event] = {}
var _members: Dictionary[int, Event] = {}
var _due: Dictionary[int, Array] = {}
# Run diagnostics, excluded from decision making and persistence.
var started := {}
var finished := {}


func event_for(id: int) -> Event:
	return _members.get(id)


func _schedule(e: Event, step: int) -> void:
	e.next_step = mini(step - step % Event.MINUTE + Event.INTERVAL, e.expires_step)
	if not _due.has(e.next_step): _due[e.next_step] = []
	_due[e.next_step].append(e.id)


func _register(e: Event) -> void:
	events[e.id] = e
	for id in e.participants: _members[id] = e


func _start(s, kind: String, ids: Array[int], goal: int, reason := "formed") -> void:
	var minimum := 1 if kind == Event.CONVERGENCE else 2
	if ids.size() < minimum or goal < 0: return
	ids.sort()
	var previous := 0
	for id in ids:
		if id <= previous or _members.has(id) or not Event.standing(s.actors[id], kind in Event.SURVIVORS): return
		previous = id
	var e := Event.new()
	sequence += 1
	e.id = sequence
	e.type = kind
	e.participants = ids
	e.objective = goal
	e.start_step = s.clock_step
	e.minimum = minimum
	e.expires_step = e.deadline()
	_register(e)
	_schedule(e, s.clock_step)
	_phase(s, e)
	e.record(s.clock_step, reason)
	started[kind] = started.get(kind, 0) + 1


## Only real listeners selected by Extended's hearing pass can join. The
## memory, wake and detail requests made there retain priority over our plans.
func heard(s, command: String, goal: int, listeners: Array[int]) -> void:
	var ids: Array[int] = []
	for id in listeners:
		var a: Dictionary = s.actors[id]
		if s.npc_is_offline(a) or a.ap <= 0 or a.busy_until >= a.memory_until: continue
		if not Event.standing(a, false) or a.memory != goal: continue
		var previous := event_for(id)
		if previous != null:
			if previous.objective == goal: continue
			release(s, id, "new_call")
		ids.append(id)
	_start(s, Event.CONVERGENCE, ids, goal, command)


## Recruitment uses the same ready pool, compartment and block as the
## collective resolver. No global discovery pass or remote occupancy query.
func consider(s, b: Dictionary, pool, outside) -> void:
	if pool.available.size() < 2: return
	var humans: Array[int] = []
	var pack: Array[int] = []
	for a in pool.available:
		if a.down or _members.has(a.id) or a.ap < s.cost(a, "move"): continue
		if a.human:
			if s.Revival.active(a): continue
			if s.behaviour_policy == s.BehaviourPolicy.REVISED and (a.has("ap_session") or a.has("field_site")): continue
			if not a.prefers_undead and a.supply_goal < 0 and a.ap > 8: humans.append(a.id)
		elif not a.wants_revive:
			pack.append(a.id)
	if pack.size() >= 2:
		var plan := Plans.hunt(s, b, pack)
		if not plan.is_empty(): _start(s, plan[0], pack, plan[1])
	if humans.size() >= 2:
		var plan := Plans.survival(s, b, humans, pool, outside)
		if plan.is_empty(): return
		if s.behaviour_policy == s.BehaviourPolicy.REVISED and plan[1] != b.id and plan[0] in [Event.RECLAIM, Event.LAB, Event.REVIVE]:
			humans = Plans.work_party(s, humans, pool, plan[0], plan[2])
		_start(s, plan[0], humans, plan[1])


func _phase(s, e: Event) -> void:
	var was := e.phase
	e.location = s.current_block(s.actors[e.participants[0]]).id
	e.phase = "on_site" if e.location == e.objective else "travelling"
	if e.type == Event.DISPERSE: e.phase = "scattering"
	for id in e.participants:
		if s.npc_in_detail(s.actors[id]):
			e.phase = "detailed"
			break
	if not was.is_empty() and was != e.phase:
		e.record(s.clock_step, "resumed" if was == "detailed" else e.phase)


func detail_changed(s, site: int) -> void:
	if _members.is_empty(): return
	var touched := {}
	for id in s.spatial.get(site, []):
		var e := event_for(id)
		if e == null or touched.has(e.id): continue
		touched[e.id] = true
		var detailed := e.phase == "detailed"
		_phase(s, e)
		if detailed and e.phase != "detailed": _review(s, e)


func moved(s, a: Dictionary, from: int, to: int) -> void:
	var e := event_for(a.id)
	if e == null: return
	var active: bool = s.simulation_levels.level_at(from) == Levels.Level.ACTIVE
	if e.type == Event.DISPERSE and to != e.objective:
		release(s, a.id, "scattered")
		return
	if a.human and (a.supply_goal >= 0 or (from == e.objective and to != e.objective)):
		release(s, a.id, "left")
		return
	if active and not s.npc_in_detail(a) and e.type != Event.CONVERGENCE \
			and s.scent_distance(a, s.blocks[e.objective]) > maxi(1, s.scent_distance(s.blocks[from], s.blocks[e.objective])):
		# An independent detailed departure is not a recall order.
		release(s, a.id, "left")
	elif a.id == e.participants[0] or active != s.npc_in_detail(a):
		_phase(s, e)


func committed(step: int, id: int, site: int, action: String) -> void:
	var e := event_for(id)
	if e != null and e.objective == site: e.record(step, action, id)


func release(s, id: int, reason: String) -> void:
	var e := event_for(id)
	if e == null: return
	e.record(s.clock_step, reason, id)
	_members.erase(id)
	e.participants.erase(id)
	if e.participants.size() < e.minimum:
		_end(e, reason)
	else:
		_phase(s, e)


func _end(e: Event, reason: String) -> void:
	for id in e.participants: _members.erase(id)
	events.erase(e.id)
	# An early end can leave a harmless ID in this short-lived bucket.
	finished[reason] = finished.get(reason, 0) + 1


func _change(s, e: Event, kind: String, goal: int) -> void:
	e.type = kind
	e.objective = goal
	e.record(s.clock_step, "changed")
	started[kind] = started.get(kind, 0) + 1
	_phase(s, e)


## Reviews, travel and expiry share at most one bucket per minute over
## the next review interval. Early ends can cause one harmless empty stop.
func next_step() -> int:
	return -1 if _due.is_empty() else _due.keys().min()


## Called before the strategic site snapshot. An event does not accrue
## missed turns. Neighbourhood and ACTIVE actors keep their own schedules.
func tick(s) -> Dictionary:
	var sites := {}
	if not _due.has(s.clock_step): return sites
	var due: Array = _due[s.clock_step]
	_due.erase(s.clock_step)
	due.sort()
	for key in due:
		var e: Event = events.get(key)
		if e == null: continue
		if s.clock_step >= e.expires_step:
			_end(e, "expired")
			continue
		_review(s, e)
		if not events.has(key): continue
		_schedule(e, s.clock_step)
		for id in e.participants:
			var a: Dictionary = s.actors[id]
			var site: int = s.current_block(a).id
			if s.simulation_levels.level_at(site) == Levels.Level.STRATEGIC and not s.npc_is_offline(a):
				sites[site] = true
	return sites


func _review(s, e: Event) -> void:
	# Loss and injection also remove a member immediately, even if they
	# stand again between updates. Check current affiliation after handoff.
	for id in e.participants.duplicate():
		var a: Dictionary = s.actors[id]
		if not Event.standing(a, e.type in Event.SURVIVORS):
			release(s, id, "unavailable")
		elif e.type == Event.CONVERGENCE and a.memory != e.objective and s.current_block(a).id != e.objective:
			release(s, id, "lost_call")
		if not events.has(e.id): return
	if e.phase == "detailed": return
	var target: Dictionary = s.blocks[e.objective]
	# Recheck with a witness. A distant destination cannot report its
	# occupants, an erased marker, new barricades or the result of a battle.
	for id in e.participants:
		var a: Dictionary = s.actors[id]
		if s.current_block(a).id != e.objective: continue
		match e.type:
			Event.HORDE:
				if s.is_building(target) and target.ruin < 3:
					_change(s, e, Plans.siege(target), target.id)
				else:
					_change(s, e, Event.DISPERSE, target.id)
			Event.SIEGE, Event.MALL:
				if target.ruin >= 3: _cleared(s, e, a, target)
			Event.RECLAIM, Event.LAB, Event.MIGRATE:
				if a.inside and target.ruin == 0 and (e.type != Event.LAB or s.powered(target)):
					_change(s, e, Event.SHELTER, target.id)
				elif e.type == Event.MIGRATE and not s.is_building(target):
					_end(e, "arrived")
				elif not a.inside: continue
			Event.REVIVE:
				if not target.revive_point or not Plans.can_serve(s, e, target): _end(e, "service_ended")
		return


func _cleared(s, e: Event, a: Dictionary, b: Dictionary) -> void:
	if e.type == Event.MALL:
		for other: Dictionary in s.npc_local_sites(a):
			if other.id == b.id or other.type != "mall" or other.ruin >= 3: continue
			if s.shared_building_interior(b, other) and not e.history.any(func(h): return h[3] == other.id):
				_change(s, e, Event.MALL, other.id)
				return
	_change(s, e, Event.DISPERSE, b.id)


## Called only within an inactive round. Shared priorities and the resolver
## still decide treatment, combat, training, all costs and every local job.
func evacuate(s, a: Dictionary, b: Dictionary) -> bool:
	var e := event_for(a.id)
	return e != null and e.type == Event.MIGRATE and guide(s, a, b)


func guide(s, a: Dictionary, b: Dictionary) -> bool:
	var e := event_for(a.id)
	if e == null or s.npc_in_detail(a): return false
	if e.type == Event.CONVERGENCE and a.memory != e.objective: return false
	if e.type in [Event.MALL, Event.SIEGE] and b.id == e.objective and b.ruin >= 3:
		_cleared(s, e, a, b)
	if e.type == Event.DISPERSE:
		s._wander(a, true)
		return true
	if not a.human and s.behaviour_policy == s.BehaviourPolicy.REVISED:
		var destination: Dictionary = s.blocks[e.objective]
		if s.npc_site_visible(a, destination) and (Plans._avoided(s, a, destination) or s.ZombieSession.stalled(s, a, destination)):
			release(s, a.id, "blocked")
			return false
		if b.id != e.objective and not s.ZombieSession.can_reach(s, a, destination): return true
	if b.id != e.objective:
		var goal: Dictionary = s.blocks[e.objective]
		if a.human and not Plans.safe_approach(s, a, goal, e.type):
			release(s, a.id, "withdrew")
			return false
		if a.human and e.type == Event.REVIVE and s.behaviour_policy == s.BehaviourPolicy.REVISED:
			if Field.depart(s, a, goal): return true
			release(s, a.id, "withdrew")
			return false
		if AI.go(s, a, goal, "event"):
			if a.human and not a.down and a.inside and s.current_block(a).id == goal.id and e.type != Event.REVIVE:
				a.home = goal.id
			return true
		release(s, a.id, "blocked")
		return false
	if a.human:
		if e.type == Event.REVIVE:
			if not b.revive_point or not Plans.can_serve(s, e, b):
				_end(e, "service_ended")
				return false
			if a.inside:
				if s.behaviour_policy == s.BehaviourPolicy.REVISED: return Field.depart(s, a, b)
				return s._try(a, "leave")
			return true # Stay with the team between triage passes.
		if not a.inside and s.is_building(b):
			if s._try(a, "enter"):
				a.home = b.id
				return true
			release(s, a.id, "blocked")
		return false
	if e.type == Event.HORDE and s.is_building(b) and b.ruin < 3:
		_change(s, e, Plans.siege(b), b.id)
	if e.type in [Event.SIEGE, Event.MALL]:
		# Called after prey, generator and ransack work. An empty room or a
		# locked door with no opener ends the pack's reason to stay.
		if a.inside:
			if s.can_be_ransacked(b) and Plans.has_worker(s, e, "ransack"): return true
			_cleared(s, e, a, b)
			if e.objective != b.id: return AI.go(s, a, s.blocks[e.objective], "event")
		elif b.barricade > 0:
			return s._try(a, "break")
		elif not s.doors_closed(b) or Plans.has_worker(s, e, "memories"):
			s._try(a, "enter")
			return true
		else:
			_change(s, e, Event.DISPERSE, b.id)
		s._wander(a, true)
		return true
	return false


func data() -> Dictionary:
	var rows := []
	for e in events.values(): rows.append(e.data())
	return {"sequence":sequence, "events":rows}


func decode(city: Dictionary) -> bool:
	var saved = city.get("world_events")
	if not saved is Dictionary or not Event.integer(saved.get("sequence"), 0, 9007199254740991): return false
	if not saved.get("events") is Array or saved.events.size() >= city.actors.size(): return false
	sequence = int(saved.sequence)
	var previous := 0
	for row in saved.events:
		var e := Event.new()
		if not e.decode(row, city, previous, sequence): return false
		for id in e.participants:
			if _members.has(id): return false
		previous = e.id
		_register(e)
		if not _due.has(e.next_step): _due[e.next_step] = []
		_due[e.next_step].append(e.id)
	return true


func reconcile(s) -> void:
	if s.simulation_levels == null:
		events.clear()
		_members.clear()
		_due.clear()
		return
	for e in events.values():
		_phase(s, e)


func integrity_errors(s) -> PackedStringArray:
	var errors := PackedStringArray()
	var count := 0
	for e in events.values():
		if e.participants.size() < e.minimum or e.next_step <= s.clock_step or _due.get(e.next_step, []).count(e.id) != 1:
			errors.append("Invalid world event deadline or size: %d" % e.id)
		var previous := 0
		for id in e.participants:
			if id <= previous or id >= s.actors.size() or event_for(id) != e \
					or not Event.standing(s.actors[id], e.type in Event.SURVIVORS):
				errors.append("Invalid world event participant: %d" % id)
			elif previous == 0 and e.location != s.current_block(s.actors[id]).id:
				errors.append("Stale world event location: %d" % e.id)
			previous = id
			count += 1
	if count != _members.size(): errors.append("World event membership count mismatch")
	return errors
