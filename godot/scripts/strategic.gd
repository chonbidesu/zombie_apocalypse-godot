extends "res://scripts/collective_actions.gd"
## Stagger distant suburbs across the interval. All work, including migration,
## commits on the city clock through the same resolver as the neighbourhood.

const SuburbIndex = preload("res://scripts/suburb_index.gd")
const WORK_WINDOW := 15
var index := SuburbIndex.new()
var _phases: Dictionary[int, Array] = {}
var _offsets := PackedInt32Array()
var interval_minutes: int = clampi(int(ProjectSettings.get_setting(
	"simulation/levels/strategic_interval_minutes", 120)), 60, 180):
	set(value):
		interval_minutes = clampi(value, 60, 180)
		_pending.clear()
		_schedule()

var assessments := 0
var migrations := 0


func _init() -> void:
	_level = Levels.Level.STRATEGIC
	_purpose = "strategic"


func rebuild(s) -> void:
	reset(s.simulation_levels)
	assessments = 0
	migrations = 0
	index = SuburbIndex.new()
	if s.simulation_levels != null: index.rebuild(s)
	_schedule()


func _schedule() -> void:
	_phases.clear()
	_offsets.resize(index.regions.size())
	for id in index.regions.size():
		var offset := id * interval_minutes / index.regions.size()
		_offsets[id] = offset
		if not _phases.has(offset): _phases[offset] = []
		_phases[offset].append(id)


func tick(s) -> void:
	if s.clock_step % CONTACT_STEPS != 0: return
	var phase: int = s.minute % interval_minutes
	if not _phases.has(phase) and _pending.is_empty(): return
	var due: Array[int] = []
	for site in _pending:
		if _pending[site] == s.clock_step: due.append(site)
	for id: int in _phases.get(phase, []):
		var region := index.regions[id]
		if region.occupied.is_empty(): continue
		assessments += 1
		for site in region.occupied:
			if s.simulation_levels.level_at(site) == _level and not _pending.has(site):
				due.append(site)
	# Snapshot sites before the first move. A new arrival in another assessed
	# block is still subject to its cooldown, including across region borders.
	due.sort()
	for site in due:
		_pending.erase(site)
		var delay := resolve_block(s, site)
		if delay == 0: continue
		var elapsed := posmod(phase - _offsets[index.by_site[site]], interval_minutes)
		if elapsed + delay / CONTACT_STEPS < WORK_WINDOW:
			_pending[site] = s.clock_step + delay


func _outside(s, a: Dictionary, b: Dictionary, pool: Pool) -> void:
	s.observe_npc_landmarks(a)
	if a in pool.technicians and s.npc_planner._service_revive_point(s, a, b): return
	if a.supply_goal >= 0 and s.npc_planner.supplies.run_trip(s, a, b): return
	# Prefer a safe entrance in sight, then an observed refuge or a public
	# landmark. Distant damage, staffing and occupancy are unknown.
	if AI.retreat(s, a, true): return
	if _travel(s, a, b): return
	s._wander(a)


func _after_maintenance(s, a: Dictionary, b: Dictionary, outside: Pool) -> void:
	if outside.threats.is_empty() and a.ap > 8:
		s.observe_npc_landmarks(a)
		if s.npc_planner._service_revive_point(s, a, b): return
		if b.ruin >= 3:
			if AI.retreat(s, a, true, true) or _travel(s, a, b): return
		if a.supply_goal >= 0:
			if s.npc_planner.supplies.run_trip(s, a, b): return
		elif a.ap >= 13 and s.minute >= a.next_trip:
			var kind: String = s.wanted_supply(a)
			if not kind.is_empty() and s.acquisition_reason(a).is_empty():
				var supplies = s.npc_planner.supplies
				supplies.observe(s, a, b, 0)
				var choice: Vector2 = supplies.choose_site(s, a, b, kind, 0.0)
				if choice.x >= 0:
					a.supply_kind = kind
					a.supply_goal = int(choice.x)
					if supplies.run_trip(s, a, b): return
	super._after_maintenance(s, a, b, outside)


func _seek_treatment(s, a: Dictionary, b: Dictionary) -> void:
	s.observe_npc_landmarks(a)
	super._seek_treatment(s, a, b)


func _attack_prey(s, a: Dictionary, prey: Dictionary, pool: Pool) -> void:
	if pool.threats.size() <= pool.humans.size() and AI.can_call(s, a, pool.people):
		var bellow: bool = s.has_skill(a, "bellow") and (
			(pool.humans.size() >= 25 and a.ap >= 10) or not s.has_skill(a, "feeding_groan"))
		if s._try(a, "bellow" if bellow else "groan"):
			a.next_groan = s.minute + 180
			return
	super._attack_prey(s, a, prey, pool)


func _investigate(s, a: Dictionary, b: Dictionary, sight: Dictionary, goal: Dictionary) -> void:
	var cleared: bool = a.avoid_site == b.id and a.avoid_until > s.minute
	if not a.inside and s.is_building(b) and (not goal.is_empty() or (not cleared and b.ruin < 3)):
		# Work on a visible barricade. A closed door without Memories of
		# Life is a dead end even when the building is lit.
		if b.barricade > 0 and s._try(a, "break"): return
		if s._try(a, "enter"): return
	if a.memory == b.id: a.memory = -1
	# Clearing a room or meeting a locked door removes that lead for a while.
	if s.is_building(b):
		a.avoid_site = b.id
		a.avoid_until = s.minute + 2 * interval_minutes
	if a.inside and not sight.is_empty() and not sight.inside and s._try(a, "leave"): return
	if not a.inside:
		var best := -1
		var score := 0
		for site: Dictionary in s.npc_local_sites(a):
			if site.id == b.id or site.ruin >= 3 or not s.is_building(site): continue
			if site.id == a.avoid_site and s.minute < a.avoid_until: continue
			var value := 0
			if site.barricade > 0: value = 3
			elif not s.doors_closed(site) or s.has_skill(a, "memories"): value = 2
			if value > score:
				score = value
				best = site.id
		if best >= 0 and AI.go(s, a, s.blocks[best]): return
	if not _travel(s, a, b): s._wander(a, true)


## Eligible workers at an exhausted site share a direction, never a balance
## of people or AP. Retain the chosen route between assessments. New local
## sightings, threats, treatment and maintenance take priority over travel.
func _travel(s, a: Dictionary, b: Dictionary) -> bool:
	var avoid: int = a.avoid_site if s.minute < a.avoid_until else -1
	if not a.route.is_empty() and a.npc_signal == "explore" and a.route_goal >= 0 and a.route_goal != avoid:
		var destination: Dictionary = s.blocks[a.route_goal]
		# A visible shelter rejected by retreat is no longer a viable lead.
		if not a.human or not s.npc_site_visible(a, destination):
			if AI.go(s, a, destination): return true
	var region := index.regions[index.by_site[b.id]]
	var goal := -1
	if a.human:
		var remembered: Array = s.npc_planner.memory.shelter_lanes(a.id, s.minute)
		var best := 0.0
		for i in remembered[0].size():
			var site: int = remembered[0][i]
			if site == avoid or s.npc_site_visible(a, s.blocks[site]): continue
			var score: float = remembered[1][i] / (1 + s.scent_distance(a, s.blocks[site]))
			if score > best:
				best = score
				goal = site
		if goal < 0: goal = _closest_landmark(s, a, region)
	if goal < 0 and not region.exits.is_empty():
		# A shared seeded route towards the next suburb. Weight by the
		# number of usable border squares and public destinations only.
		var elapsed := posmod(s.minute - _offsets[index.by_site[b.id]], interval_minutes)
		var stream = s.abstract_rng(region.sites[0], s.clock_step - elapsed * CONTACT_STEPS, "migration")
		var total := 0
		for next in region.exits:
			var other := index.regions[next]
			var weight := region.exits[next].size() + other.landmarks.size()
			total += weight
			if stream.randi_range(1, total) > weight: continue
			var choices: Array = other.landmarks if not other.landmarks.is_empty() else region.exits[next]
			goal = choices[stream.randi_range(0, choices.size() - 1)]
	if goal < 0 or goal == avoid: return false
	a.npc_signal = "explore"
	return AI.go(s, a, s.blocks[goal])


func _closest_landmark(s, a: Dictionary, region: SuburbIndex.Suburb) -> int:
	var best := -1
	var distance := 1000
	var candidates := region.exits.keys()
	candidates.push_front(index.by_site[s.current_block(a).id])
	for id: int in candidates:
		for site in index.regions[id].landmarks:
			var d: int = s.scent_distance(a, s.blocks[site])
			if d <= 1 or d >= distance or (a.avoid_site == site and a.avoid_until > s.minute): continue
			best = site
			distance = d
	return best
