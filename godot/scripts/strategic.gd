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


func next_step(minute: int) -> int:
	# Offsets are sorted by region ID. Phase zero starts the next interval.
	var phase := minute % interval_minutes
	var index_after := _offsets.bsearch(phase + 1)
	var offset := _offsets[index_after] if index_after < _offsets.size() else interval_minutes
	return _next_round(minute, minute - phase + offset)


func tick(s) -> void:
	if s.clock_step % CONTACT_STEPS != 0: return
	var extra: Dictionary = s.world_events.tick(s)
	var phase: int = s.minute % interval_minutes
	if not _phases.has(phase) and _pending.is_empty() and extra.is_empty(): return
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
	# A group can request a round at its actual position between assessments.
	# Coalesce with ordinary work, including an existing cooldown follow-up.
	if not extra.is_empty():
		for site in due: extra.erase(site)
		for site in extra:
			if not _pending.has(site): due.append(site)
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


## Eligible workers at an exhausted site share a direction, never a balance
## of people or AP. Retain the chosen route between assessments. New local
## sightings, threats, treatment and maintenance take priority over travel.
func _travel(s, a: Dictionary, b: Dictionary) -> bool:
	if a.has("ap_session"): s.sessions.finish(a)
	var avoid: int = a.avoid_site if s.minute < a.avoid_until else -1
	if not a.route.is_empty() and a.npc_signal == "explore" and a.route_goal >= 0 and a.route_goal != avoid:
		var destination: Dictionary = s.blocks[a.route_goal]
		# A visible shelter rejected by retreat is no longer a viable lead.
		if not a.human or not s.npc_site_visible(a, destination):
			if AI.go(s, a, destination): return true
	var goal := travel_target(s, a, b)
	if goal < 0: return false
	a.npc_signal = "explore"
	return AI.go(s, a, s.blocks[goal])


func travel_target(s, a: Dictionary, b: Dictionary) -> int:
	var avoid: int = a.avoid_site if s.minute < a.avoid_until else -1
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
	return goal if goal != avoid else -1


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
