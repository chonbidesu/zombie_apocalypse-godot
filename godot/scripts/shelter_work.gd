extends RefCounted
## Local jobs for both collective schedulers. A lead is at most one block
## away and each assessment rechecks it. The interior can still be occupied.

const AI = preload("res://scripts/npc_ai.gd")
const C = preload("res://scripts/catalog.gd")
const Planner = preload("res://scripts/npc_utility/planner.gd")
const Suburbs = preload("res://scripts/suburb_index.gd")
const VSB: int = C.BARRICADE_MAX_STRENGTH[4]


static func service(kind: String) -> bool:
	return kind in Suburbs.PUBLIC_RESOURCES or kind == "necrotech_lab"


static func maintain_entry(s, a: Dictionary, here: Dictionary) -> bool:
	if a.ap < 20 or here.npc_entry < 0 or not s.has_skill(a, "construction"): return false
	# Interrupt even an ongoing search at home, but don't hijack another trip.
	if a.supply_goal >= 0 and (here.id != a.home or a.supply_goal != here.id): return false
	var entry: Dictionary = s.blocks[here.npc_entry]
	if not entry.npc_ingress or entry.ruin != 0 or s.scent_distance(here, entry) != 1: return false
	if s.barricade_strength(entry) >= VSB or Planner._outside_hostiles(s, entry) > 0: return false
	if not s.can_free_run_between(a, here, entry) or not s.can_free_run_between(a, entry, here): return false
	if not AI.go(s, a, entry, "reinforce"): return false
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


static func reclaim_target(s, a: Dictionary, here: Dictionary, services_only := false) -> Dictionary:
	if a.supply_goal >= 0 or a.hp <= 22 or a.infected or a.ap < 12: return {}
	if a.inside and (a.ap < 20 or here.ruin > 0 or not s.has_skill(a, "construction")): return {}
	var best: Dictionary = {}
	var score := 0
	for site: Dictionary in s.npc_local_sites(a):
		if site.ruin == 0 or site.fort != here.fort or site.barricade > 4: continue
		# A ruin is visible from the street. Lesser damage requires a view in.
		if site.ruin < 3 and not s.entrance_is_open(site): continue
		if site.id == a.avoid_site and a.avoid_until > s.minute: continue
		if Planner._outside_hostiles(s, site) > 0: continue
		var kind: String = s.visible_type(site, a)
		var valuable := service(kind)
		if services_only and not valuable: continue
		if site.ruin >= 3:
			if not s.has_skill(a, "construction") or s.item_kind(a, "toolbox").is_empty(): continue
			if s.repair_cost(site) + 3 > a.ap: continue
			if s.is_dark_building(site) and not s.powered(site) and (
					s.item_kind(a, "fuel_can").is_empty() or s.item_kind(a, "portable_generator").is_empty()): continue
		var value := 1
		if valuable: value += 4
		if kind in ["hospital", "necrotech_lab"]: value += 3
		if site.npc_ingress: value += 8
		if site.id == here.id or site.id == a.route_goal: value += 2
		if value > score:
			score = value
			best = site
	return best
