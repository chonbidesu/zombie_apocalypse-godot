extends RefCounted
## Shared decisions for REVISED. The owner still supplies perception, routes,
## initiative, attack rolls and the actual price of every command.
const C = preload("res://scripts/catalog.gd")
const STALLED := 12
const REBUILT := 36
# An exhausted zombie takes ten hours to bank another twenty AP. The
# net change must survive that rest, including the next strategic phase.
const SIEGE_MINUTES := 1440


static func avoided(s, a: Dictionary, site: Dictionary) -> bool:
	return a.avoid_site == site.id and a.avoid_until > s.minute


static func abandon(s, a: Dictionary, site: Dictionary) -> void:
	if a.memory == site.id: a.memory = -1
	if a.route_goal == site.id: a.route.clear()
	if a.has("ap_session") and a.ap_session.goal == site.id: s.sessions.finish(a)
	a.avoid_site = site.id
	a.avoid_until = s.minute + (2 * s.strategic.interval_minutes if s.strategic.resolving else 90)


static func locked(s, a: Dictionary, site: Dictionary) -> bool:
	return site.barricade == 0 and s.doors_closed(site) and not s.has_skill(a, "memories")


# Scent Trail persists while its source stays in range. The same address
# every turn isn't a fresh sighting behind a repeatedly rebuilt wall.
# Keep the actual trail so that a move immediately supplies a new lead.
static func trail(s, a: Dictionary) -> Dictionary:
	var prey: Dictionary = s.scent_trail_target(a)
	if prey.is_empty() or not a.has("siege_observation"): return prey
	var old: Dictionary = a.siege_observation
	var site: Dictionary = s.current_block(prey)
	if site.id != old.site or old.until <= s.minute or old.get("swings",0) < REBUILT: return prey
	# Recheck a changed entrance only within observation range. Both
	# callers also check for visible prey when the trail is set aside.
	if s.npc_site_visible(a,site) and not stalled(s,a,site): return prey
	return {}


# Keep a single observation of an unsupported assault. A wall that is
# actually coming down, help, a call or direct evidence warrants another try.
static func stalled(s, a: Dictionary, site: Dictionary) -> bool:
	if not a.has("siege_observation") or site.id != a.siege_observation.site: return false
	var old: Dictionary = a.siege_observation
	var wall: int = s.barricade_strength(site)
	if old.until <= s.minute or not wall or (a.memory == site.id and a.memory_until > s.minute and a.npc_signal in ["groan", "gesture"]):
		a.erase("siege_observation")
		return false
	# A successful strike isn't progress if defenders keep replacing it.
	# Compare the net result over most of a login. A weakening wall, a
	# fresh call or a sighting still takes priority over dispersal.
	if old.get("swings",0) >= REBUILT and wall >= old.get("start",wall): return true
	if old.strength != wall or s.powered(site) or old.attempts < STALLED: return false
	if old.has("swings") and old.until - s.minute <= SIEGE_MINUTES - 360: return false
	for id in s.spatial.get(site.id, []):
		var other: Dictionary = s.actors[id]
		if id != a.id and not other.inside and not other.human and not other.down and not other.wants_revive:
			return false
	return true


static func pounding(s, a: Dictionary, here: Dictionary, before: int) -> void:
	var after: int = s.barricade_strength(here)
	if not after:
		a.erase("siege_observation")
		return
	var old: Dictionary = a.get("siege_observation", {})
	if old.get("site") != here.id or old.until <= s.minute or before < old.get("start",before) - 2:
		old = {"site":here.id, "strength":before, "attempts":0, "start":before, "swings":0}
		a.siege_observation = old
	old.until = s.minute + SIEGE_MINUTES
	old.swings = mini(REBUILT, old.get("swings",0) + 1)
	old.start = old.get("start",before)
	old.attempts = mini(STALLED, old.attempts + 1) if after == before and old.strength == before else 0
	old.strength = after


static func valid(old: Variant, city: Dictionary) -> bool:
	if not old is Dictionary: return false
	var limits := {"site":city.blocks.size()-1, "strength":21, "attempts":STALLED,
		"until":int(city.clock_step)/C.CLOCK_STEPS_PER_MINUTE+(SIEGE_MINUTES if old.has("swings") else 360)}
	if old.has("start") or old.has("swings"):
		limits.start = 21
		limits.swings = REBUILT
	for key in limits:
		var n = old.get(key)
		if typeof(n) not in [TYPE_INT, TYPE_FLOAT] or n != int(n) or n < int(key not in ["site","attempts"]) or n > limits[key]: return false
		old[key] = int(n)
	return true


# A sighting or trail wins over an old failed visit. A call is consumed on
# inspection, so a later call to the same address is fresh information.
static func investigate(s, a: Dictionary, site: Dictionary) -> bool:
	if locked(s, a, site): return false
	if a.memory == site.id and a.memory_until > s.minute and a.npc_signal in ["groan", "gesture"]:
		a.erase("siege_observation")
		return true
	if site.barricade: return not stalled(s, a, site)
	return not avoided(s, a, site)


static func support_call(s, a: Dictionary, humans: int) -> String:
	if s.has_skill(a, "bellow") and (humans >= 25 or not s.has_skill(a, "feeding_groan")) \
			and a.ap >= s.cost(a, "bellow") + s.cost(a, "attack"):
		return "bellow"
	if s.has_skill(a, "feeding_groan") and a.ap >= s.cost(a, "groan") + s.cost(a, "attack"):
		return "groan"
	return ""


static func travel_ap(s, a: Dictionary, goal: Dictionary) -> int:
	var travel: int = s.scent_distance(a, goal) * s.cost(a, "move")
	if a.inside: travel += s.cost(a, "leave")
	return travel


static func can_reach(s, a: Dictionary, goal: Dictionary) -> bool:
	return a.ap >= travel_ap(s, a, goal) + s.cost(a, "attack")


# Include only visible exterior evidence. Never ask who is behind a wall.
static func wall_lead(s, a: Dictionary, here: Dictionary) -> Dictionary:
	if a.inside: return {}
	if here.barricade and investigate(s, a, here): return here
	if a.ap < s.cost(a, "move") + s.cost(a, "attack"): return {}
	for site in s.npc_local_sites(a):
		if site.id == here.id or not site.barricade or not investigate(s, a, site): continue
		if s.navigation.are_points_connected(here.id, site.id, false): return site
	return {}
