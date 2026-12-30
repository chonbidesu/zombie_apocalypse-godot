extends RefCounted
## Owner-side intentions for multi-turn jobs. AP lives only on the actor.
## The arrival index is derived from the sparse actor records, never saved twice.
const C = preload("res://scripts/catalog.gd")
const Schedule = preload("res://scripts/npc_utility/scheduler.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const MINUTE := C.CLOCK_STEPS_PER_MINUTE
const SPACING := 3 * MINUTE
# A detailed departure may have a 3.6 minute deadline on a fractional minute.
const MAX_DELAY := 5 * MINUTE
const MAX_SEARCHES := 8
const BASE_FOLLOWUPS := 8
# A distant supply run has to get out and back as well as search. Allow
# four more travel turns. Longer trips may still span assessments.
const MAX_FOLLOWUPS := BASE_FOLLOWUPS + 4
# An eight-block service trip, three scan/injection pairs and re-entry.
const SERVICE_FOLLOWUPS := 23
const MAX_FREE := 2
const LIFETIME := 180 * MINUTE
const MAX_STRIKES := 5
const OBJECTIVES := ["supply", "field", "return", "repair", "reinforce", "event", "hunt", "treatment", "sortie", "service", "recover"]
const SECONDARY := ["", "return", "revive", "enter", "attack"]
const SORTIE_PHASES := ["attack", "return", "aid", "whack", "fak"]
var arrivals := Schedule.new()
var _following := false
# Diagnostic only. Never read by decisions or serialized.
var plans := 0
var estimates := 0
var requests := 0
var dispatches := 0
var workers := 0
var actions := 0


func reset() -> void:
	arrivals.clear()
	plans = 0
	estimates = 0
	requests = 0
	dispatches = 0
	workers = 0
	actions = 0


func finish(a: Dictionary) -> void:
	if a.erase("ap_session"): arrivals.cancel(a.id)


func can_depart() -> bool:
	return not _following


## Never assume a future refill or count a secondary activity against the
## emergency margin. The caller can still choose an urgent retreat.
static func funded(a: Dictionary, action_ap: int, travel_ap: int, return_ap: int, emergency_ap: int) -> bool:
	return a.ap >= action_ap + travel_ap + return_ap + emergency_ap


func plan(s, a: Dictionary, primary: String, goal: int, secondary: String, safe_site: int,
		action_ap: int, travel_ap: int, return_ap: int, emergency_ap: int, target := -1) -> void:
	estimates += 1
	var job: Dictionary = a.get("ap_session", {})
	if job.is_empty():
		# A different opportunity discovered on an extra turn cannot renew the
		# chain. Only a regular assessment or detailed turn can open a new one.
		var trip: bool = primary == "supply" and goal != safe_site and not s.npc_in_detail(a)
		var allowance := MAX_FOLLOWUPS if trip else BASE_FOLLOWUPS
		if primary == "service": allowance = SERVICE_FOLLOWUPS
		job = {"start_ap":a.ap, "expires":s.clock_step + LIFETIME, "due":0,
			"remaining":0 if _following else allowance, "searches":0, "free":0}
		a.ap_session = job
	if job.get("primary") != primary or job.get("goal") != goal:
		plans += 1
		job.searches = 0
		if primary == "sortie": job.strikes = 0
		else: job.erase("strikes")
	job.primary = primary
	job.secondary = secondary
	job.goal = goal
	job.target = target
	job.safe_site = safe_site
	job.action_ap = action_ap
	job.travel_ap = travel_ap
	job.return_ap = return_ap
	job.emergency_ap = emergency_ap


## An existing lead, never a speculative route or a search for unseen targets.
## The regular local chooser checks the lead again on arrival.
func approach(s, a: Dictionary, goal: Dictionary, primary: String, target := -1) -> bool:
	var distance: int = s.scent_distance(a, goal)
	var travel: int = distance * s.cost(a, "move")
	var cover: int = (goal.id if primary == "return" else a.home) if a.human else -1
	var back: int = s.scent_distance(goal, s.blocks[cover]) + 1 if a.human else 0
	var activity := "attack" if primary == "hunt" else "enter"
	var price: int = s.repair_cost(goal) if primary == "repair" else s.cost(a, activity)
	if primary == "repair":
		travel += int(a.inside) + 1
		back += 1
	if primary == "reinforce":
		back = distance
		price = s.cost(a, "barricade")
	if a.human and primary in ["hunt", "repair", "reinforce"] and not funded(a, price, travel, back, 8): return false
	if primary == "return": back = 0
	plan(s, a, primary, goal.id, "return" if primary == "reinforce" else activity,
		cover, price, travel, back, 8 if a.human else 0, target)
	return true


## An ordinary decision supersedes an outstanding invitation at this step.
func begin(s, a: Dictionary) -> void:
	var job: Dictionary = a.ap_session
	if job.due:
		arrivals.cancel(a.id)
		job.due = 0
	if job.expires <= s.clock_step:
		if job.primary == "supply":
			a.supply_kind = ""
			a.supply_goal = job.safe_site
		if job.primary == "field":
			if a.inside: a.erase("field_site")
			else: a.field_site = -1
		if job.primary == "service":
			a.avoid_site = job.goal
			a.avoid_until = s.minute + 180
		if job.primary in ["sortie", "service", "recover"] and not a.inside: a.field_site = -1
		finish(a)
	elif job.primary == "event":
		var group = s.world_events.event_for(a.id)
		if group == null or group.objective != job.goal: finish(a)
	elif job.primary == "supply" and (a.supply_goal != job.goal or a.home != job.safe_site):
		finish(a)
	elif job.primary == "treatment" and (not a.wants_revive or s.current_block(a).id == job.goal):
		finish(a)
	elif job.primary == "repair" and s.npc_site_visible(a, s.blocks[job.goal]):
		var goal: Dictionary = s.blocks[job.goal]
		if goal.ruin == 0 or (goal.ruin >= 3 and s.item_kind(a, "toolbox").is_empty()):
			finish(a)


## Both planners can continue an outing after ownership changes. Emergency
## responses and newly observed patients are considered before this point.
func resume_trip(s, a: Dictionary, here: Dictionary) -> bool:
	if a.supply_goal < 0 or not a.has("ap_session"): return false
	var job: Dictionary = a.ap_session
	if job.primary == "return" or (job.primary == "supply" and job.secondary == "return"):
		return s.npc_planner.supplies.run_trip(s, a, here)
	return false


## Only actually committed commands can request more work. Purchases, ordinary combat,
## idle turns and unrelated activities give control back to normal scheduling.
func committed(s, a: Dictionary, command: String, price: int) -> void:
	var job: Dictionary = a.ap_session
	job.free = mini(job.free + 1, MAX_FREE) if price == 0 else 0
	match command:
		"leave", "move":
			job.travel_ap = maxi(0, job.travel_ap - price)
		"enter":
			if job.primary in ["sortie", "service", "recover"] or (job.primary == "return" and s.current_block(a).id == job.goal):
				if job.primary == "return" and a.supply_goal == job.goal and a.supply_kind.is_empty():
					a.supply_goal = -1
					a.next_trip = s.minute + 30 + int(a.id) % 20
				# Spend an existing invitation under cover. Clear the finished
				# outing so the next turn cannot resume a strike or injection.
				if a.human and a.xp >= 75 and not s.npc_in_detail(a) and not s.npc_planner._target_skill(s, a).is_empty():
					var site: int = s.current_block(a).id
					if job.primary == "service":
						# Only a service record may exceed the ordinary save limit.
						job.remaining = mini(job.remaining, MAX_FOLLOWUPS)
						job.erase("demand")
						job.erase("departure_hp")
					plan(s, a, "return", site, "", site, 0, 0, 0, 0)
					park(s, a)
					if job.due: return
				finish(a)
				return
		"barricade":
			if job.primary != "reinforce":
				finish(a)
				return
		"attack":
			if job.primary != "sortie":
				finish(a)
				return
			job.strikes += 1
		"search", "manufacture", "drop":
			if job.primary != "supply":
				finish(a)
				return
			if command != "drop": job.searches = mini(job.searches + 1, MAX_SEARCHES)
		"extract", "revive", "heal":
			if command == "heal" and job.primary == "sortie":
				job.secondary = "return"
			elif a.inside or job.primary not in ["field", "service"]:
				finish(a)
				return
		"stand":
			if job.primary != "recover":
				finish(a)
				return
		_:
			finish(a)
			return
	if s.simulation_levels != null and not s.npc_in_detail(a): park(s, a)


func park(s, a: Dictionary) -> void:
	var job: Dictionary = a.ap_session
	if job.remaining <= 0 or job.free >= MAX_FREE or a.down or a.dormant or s.npc_is_offline(a): return
	var earliest := maxi(s._npc_due(a), ceili(a.busy_until * MINUTE - 0.00001))
	var due := maxi(earliest, s.clock_step + SPACING)
	due = ((due + MINUTE - 1) / MINUTE) * MINUTE
	if due > s.clock_step + MAX_DELAY or due >= job.expires: return
	if job.due == due: return
	job.due = due
	arrivals.add(a.id, due)
	requests += 1


# Downed humans have no seeker job. Derive a single collective stand
# invitation from the same deadlines used by detailed scheduling.
func stand_due(s, a: Dictionary) -> void:
	arrivals.cancel(a.id)
	if s.npc_in_detail(a): return
	var interval: int = s.NpcGate.AP_INTERVAL_STEPS
	var needed := maxi(0, s.cost(a, "stand") - a.ap)
	var due := maxi(s._npc_due(a), ceili(a.busy_until * MINUTE - 0.00001))
	due = maxi(due, (s.clock_step / interval + needed) * interval)
	due = maxi(due, maxi(a.ready_at * MINUTE, s.clock_step + 1))
	arrivals.add(a.id, ((due + MINUTE - 1) / MINUTE) * MINUTE)


func handoff(s, a: Dictionary) -> void:
	if a.human and a.down:
		stand_due(s, a)
		return
	if not a.has("ap_session"): return
	if s.npc_in_detail(a):
		arrivals.cancel(a.id)
		a.ap_session.due = 0
	elif a.ap_session.due:
		arrivals.add(a.id, a.ap_session.due)
	else:
		park(s, a)


## Run after ordinary work, even outside the strategic phase window. Group by
## current site and include everyone as potential targets, only invitees as workers.
func tick(s) -> void:
	var ids := arrivals.take(s.clock_step)
	if ids.is_empty(): return
	var sites := {}
	for id in ids:
		var a: Dictionary = s.actors[id]
		if s.npc_in_detail(a) or a.dormant: continue
		if not (a.human and a.down):
			if not a.has("ap_session") or a.ap_session.due != s.clock_step: continue
			var job: Dictionary = a.ap_session
			job.due = 0
			if a.down or s.npc_is_offline(a): continue
			if s._npc_due(a) > s.clock_step or a.busy_until > s.now(): continue
			if job.remaining <= 0 or job.expires <= s.clock_step: continue
			job.remaining -= 1
		var site: int = s.current_block(a).id
		if not sites.has(site): sites[site] = {}
		sites[site][id] = true
		workers += 1
	var ordered := sites.keys()
	ordered.sort()
	_following = true
	for site in ordered:
		var owner = s.strategic if s.simulation_levels.level_at(site) == Levels.Level.STRATEGIC else s.neighbourhood
		var before: int = owner.actions
		owner.resolve_block(s, site, sites[site])
		actions += owner.actions - before
		dispatches += 1
	_following = false


## Normalize JSON numbers and reject malformed references before replacing the city.
static func valid(job: Variant, city: Dictionary) -> bool:
	if not job is Dictionary or job.get("primary") not in OBJECTIVES: return false
	if job.get("secondary") not in (SORTIE_PHASES if job.primary == "sortie" else SECONDARY): return false
	var bounds := {"start_ap":C.AP_CAP, "goal":city.blocks.size()-1, "safe_site":city.blocks.size()-1,
		"target":city.actors.size()-1, "expires":int(city.clock_step)+LIFETIME, "due":int(city.clock_step)+MAX_DELAY,
		"remaining":MAX_FOLLOWUPS, "searches":MAX_SEARCHES, "free":MAX_FREE,
		"action_ap":2147483647, "travel_ap":2147483647, "return_ap":2147483647, "emergency_ap":C.AP_CAP}
	if job.primary == "sortie": bounds.strikes = MAX_STRIKES
	if job.primary == "service":
		if job.secondary not in ["revive", "return"]: return false
		bounds.remaining = SERVICE_FOLLOWUPS
		bounds.departure_hp = 60
		bounds.demand = city.actors.size()
	if job.primary == "recover" and job.secondary != "enter": return false
	for key in bounds:
		var value = job.get(key)
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or value != int(value): return false
		if value < (-1 if key in ["safe_site", "target"] else 0) or value > bounds[key]: return false
		job[key] = int(value)
	if job.primary in ["field", "supply", "return", "service", "recover"] and job.safe_site < 0: return false
	if job.primary == "sortie":
		if job.safe_site < 0 or job.target < 0: return false
		if job.secondary in ["aid", "whack"] and job.strikes != 0: return false
		if job.secondary == "fak" and job.strikes != 1: return false
	return job.due == 0 or (job.due > city.clock_step and job.due < job.expires and job.due % MINUTE == 0 and job.remaining > 0)
