extends RefCounted
## Local jobs for detailed and collective turns. A lead is at most one block
## away and each assessment rechecks it. The interior can still be occupied.

const AI = preload("res://scripts/npc_ai.gd")
const C = preload("res://scripts/catalog.gd")
const Field = preload("res://scripts/npc_utility/field_work.gd")
const Pref = preload("res://scripts/npc_utility/preferences.gd")
const Suburbs = preload("res://scripts/suburb_index.gd")
const VSB: int = C.BARRICADE_MAX_STRENGTH[4]


static func service(kind: String) -> bool:
	return kind in Suburbs.PUBLIC_RESOURCES or kind == "necrotech_lab"


# Use visible numbers, not the attackers selected for this scheduler round.
# A lone builder can keep up with light pressure. Fresh repeated breaches
# need actual support, especially when there is no wall left to buy time.
static func losing(s, here: Dictionary, people: Array, outside: int) -> bool:
	if outside == 0: return false
	var defenders := 0
	var builders := 0
	for other in people:
		if other.down or not other.human: continue
		defenders += 1
		if s.has_skill(other, "construction"): builders += 1
	var wall: int = s.barricade_strength(here)
	if wall <= 1 and outside > defenders and here.get("last_breach", -9999) > s.minute - 45: return true
	return outside > defenders + builders + int(wall >= 8)


# Only on the owner, after contact and treatment. A reinforcement invitation
# never extends its own deadline. Keep AP for productive work and withdrawal.
static func defend(s, a: Dictionary, here: Dictionary, people: Array) -> bool:
	if here.ruin:
		return s.ApSessions.funded(a, s.repair_cost(here), 0, 0, Field.RESERVE) \
			and AI.clear_for_repair(s, a, here) and s._try(a, "repair")
	var builder: bool = s.has_skill(a, "construction")
	if not builder and (here.barricade or s.item_kind(a, "length_of_pipe").is_empty()): return false
	var job: Dictionary = a.get("ap_session", {})
	var continuing: bool = job.get("primary") == "reinforce"
	# Wounds limit travel, not the ability to shore up the room just
	# reached. Infection still makes repeated actions dangerous.
	if not s.can_barricade(here) or a.infected: return false
	if a.supply_goal >= 0 and here.id != a.home and not continuing: return false
	if not job.is_empty() and not continuing and job.primary not in ["return", "supply"]: return false
	if a.supply_kind != "" and a.supply_kind != "length_of_pipe" and here.last_pounding < s.minute - 30: return false
	var pressure := Field.street_danger(s, here, true)
	var wall: int = s.barricade_strength(here)
	var reserve := 10 if pressure or here.npc_ingress else (16 if wall < VSB else 24)
	if builder and not pressure and not here.npc_ingress and not continuing:
		reserve += 3 - Pref.level(s, a, Pref.Trait.DEFENCE)
	var price: int = s.cost(a, "barricade")
	var back := int(continuing and here.id != job.safe_site)
	if s.ApSessions.funded(a, price, 0, back, reserve) and not losing(s, here, people, pressure):
		var target: int = s.npc_planner._shelter_target(s, a, here, people, true) if builder else 1
		if wall < target and s.reason(a, "barricade").is_empty():
			if a.supply_kind == "length_of_pipe" and here.id == a.home:
				a.supply_kind = ""
				a.supply_goal = -1
				a.next_trip = s.minute + 45
			if builder and (continuing or job.is_empty()):
				s.sessions.plan(s, a, "reinforce", here.id, "return", job.safe_site if continuing else here.id,
					price, 0, back, reserve)
			return s._try(a, "barricade")
		if builder and a.hp > 22 and wall >= VSB and not pressure and maintain_entry(s, a, here): return true
	if continuing:
		s.sessions.finish(a)
		if back and a.supply_goal == a.home:
			return s.npc_planner.supplies.run_trip(s, a, here)
	# Once the room is secure, give nearby repairs a chance before
	# another sortie. The target check still budgets light and the return.
	if builder and not pressure and wall >= VSB and a.ap >= 20 and not s.item_kind(a, "toolbox").is_empty() \
			and s.item_kind(a, "portable_generator").is_empty() and s.item_kind(a, "fuel_can").is_empty():
		return reclaim(s, a, here, service(here.type))
	# Bring the equipment along before lighting a less useful building.
	if builder and not pressure and not service(here.type) and not s.item_kind(a, "portable_generator").is_empty():
		return reclaim(s, a, here, true)
	return false


static func maintain_entry(s, a: Dictionary, here: Dictionary) -> bool:
	if a.ap < 20 or here.npc_entry < 0 or not s.has_skill(a, "construction"): return false
	# Interrupt even an ongoing search at home, but don't hijack another trip.
	if a.supply_goal >= 0 and (here.id != a.home or a.supply_goal != here.id): return false
	var entry: Dictionary = s.blocks[here.npc_entry]
	if not entry.npc_ingress or entry.ruin != 0 or s.scent_distance(here, entry) != 1: return false
	if s.barricade_strength(entry) >= VSB or Field.street_danger(s, entry, s.behaviour_policy == s.BehaviourPolicy.REVISED) > 0: return false
	if s.behaviour_policy == s.BehaviourPolicy.REVISED and (not s.can_barricade(entry) or here.id != a.home): return false
	if s.behaviour_policy == s.BehaviourPolicy.REVISED and here.get("last_entry_trip", -9999) > s.minute - 15: return false
	if not s.can_free_run_between(a, here, entry) or not s.can_free_run_between(a, entry, here): return false
	if not AI.go(s, a, entry, "reinforce"): return false
	if s.behaviour_policy == s.BehaviourPolicy.REVISED: here.last_entry_trip = s.minute
	# Use the normal return trip after the entry's own maintenance pass.
	a.home = here.id
	a.supply_goal = here.id
	a.supply_kind = ""
	return true


static func reclaim(s, a: Dictionary, here: Dictionary, services_only := false) -> bool:
	var best := reclaim_target(s, a, here, services_only)
	if best.is_empty(): return false
	if here.id != best.id: return AI.go(s, a, best, "repair")
	if not s._try(a, "enter"): return false
	a.home = here.id
	return true


# Once a day, inspect the streets on a short circuit to a public resource.
# Never preselect a remote ruin. Stop when a repair is actually visible,
# or head back to the original entrance while both legs are still funded.
static func patrol(s, a: Dictionary, here: Dictionary) -> bool:
	if a.has("ap_session") and a.ap_session.primary == "patrol":
		var job: Dictionary = a.ap_session
		if a.inside or a.infected or a.hp < 35 or Field.street_danger(s,here):
			s.sessions.finish(a)
			return false
		if reclaim(s,a,here): return true
		var goal: Dictionary = s.blocks[job.goal]
		var home: Dictionary = s.blocks[job.safe_site]
		var back: int = s.scent_distance(a,home) + 1
		if not s.npc_site_visible(a,goal) and a.ap >= Field.RESERVE + back + 3 and (s.npc_in_detail(a) or job.remaining > back + 1):
			var path: PackedInt64Array = s.query_route(here.id,goal.id)
			if path.size() > 1 and not Field.street_danger(s,s.blocks[path[1]],true) and AI.go(s,a,goal): return true
		a.supply_goal = home.id
		a.supply_kind = ""
		return s.npc_planner.supplies.run_trip(s,a,here)
	if not a.inside or a.ap < 36 or a.hp < 40 or a.infected or a.supply_goal >= 0 or a.has("ap_session"): return false
	if a.home != here.id or not here.fort.is_empty() or here.ruin or here.barricade > 4 or s.barricade_strength(here) < VSB: return false
	if not s.has_skill(a,"construction") or s.item_kind(a,"toolbox").is_empty() or not s.sessions.can_depart(): return false
	var day: int = s.minute / 1440
	if a.get("patrol_day",-1) == day or s.minute < a.next_trip or Field.street_danger(s,here,true): return false
	var leads: Array = s.npc_addresses(a,"hospital",5)
	leads.append_array(s.npc_addresses(a,"hardware",5))
	for i in leads.size():
		var id: int = leads[(day+a.id+i) % leads.size()]
		var site: Dictionary = s.blocks[id]
		var hops: int = s.scent_distance(a,site)
		if hops < 2 or (a.avoid_site == id and a.avoid_until > s.minute): continue
		var path: PackedInt64Array = s.query_route(here.id,id)
		if path.size() != hops+1 or Field.street_danger(s,s.blocks[path[1]],true): continue
		s.sessions.plan(s,a,"patrol",id,"return",here.id,1,hops+1,hops+1,Field.RESERVE)
		if s._try(a,"leave"):
			a.patrol_day = day
			return true
		s.sessions.finish(a)
		return false
	return false


static func reclaim_target(s, a: Dictionary, here: Dictionary, services_only := false) -> Dictionary:
	if a.supply_goal >= 0 or a.hp <= 22 or a.infected or a.ap < 12: return {}
	if s.behaviour_policy == s.BehaviourPolicy.REVISED and a.has("ap_session") and a.ap_session.primary not in ["repair","patrol"]: return {}
	if a.inside and (a.ap < 20 or here.ruin > 0 or not s.has_skill(a, "construction")): return {}
	var best: Dictionary = {}
	var score := 0
	for site: Dictionary in s.npc_local_sites(a):
		if site.ruin == 0 or site.fort != here.fort or site.barricade > 4: continue
		# A ruin is visible from the street. Lesser damage requires a view in.
		if site.ruin < 3 and not s.entrance_is_open(site): continue
		if site.id == a.avoid_site and a.avoid_until > s.minute: continue
		if Field.street_danger(s, site) > 0: continue
		var kind: String = s.visible_type(site, a)
		var valuable := service(kind)
		if services_only and not valuable: continue
		if s.behaviour_policy == s.BehaviourPolicy.REVISED:
			# Reserve both legs, the repair debt and emergency AP. Wait for
			# nearby attackers to disperse before committing to an open ruin.
			var travel: int = int(a.inside) + int(site.id != here.id) + 1
			var light: int = 2 if site.ruin >= 3 and s.is_dark_building(site) and not s.powered(site) else 0
			if not s.ApSessions.funded(a, s.repair_cost(site) + light, travel, 3, Field.RESERVE): continue
			if not AI.clear_for_repair(s, a, site): continue
		if site.ruin >= 3:
			if not s.has_skill(a, "construction") or s.item_kind(a, "toolbox").is_empty(): continue
			if s.repair_cost(site) + 3 > a.ap: continue
			var installed: bool = s.behaviour_policy == s.BehaviourPolicy.REVISED and site.generator
			if s.is_dark_building(site) and not s.powered(site) and (
					s.item_kind(a, "fuel_can").is_empty() or (not installed and s.item_kind(a, "portable_generator").is_empty())): continue
		var value := 1
		if valuable: value += 4
		if kind in ["hospital", "necrotech_lab"]: value += 3
		if site.npc_ingress: value += 8
		if site.id == here.id or site.id == a.route_goal: value += 2
		if value > score:
			score = value
			best = site
	return best
