extends RefCounted
## Derived block membership. Mutate on the live simulation's owning thread.

signal active_changed(site: int, active: bool)
signal left_neighbourhood(site: int)
signal left_strategic(site: int)

enum Mode { LEGACY, HYBRID }
enum Level { ACTIVE, NEIGHBOURHOOD, STRATEGIC }

const DEFAULT_ACTIVE_RADIUS := 3
const DEFAULT_ACTIVE_RETENTION_RADIUS := 5
const DEFAULT_NEIGHBOURHOOD_RADIUS := 10

var _width: int
var _bounds: Rect2i
var _active_radius: int
var _retention_radius: int
var _neighbourhood_radius: int
var _centre := Vector2i(-1, -1)
var _active_area: Rect2i
var _retention_area: Rect2i
var _neighbourhood_area: Rect2i
var _radial_active: Dictionary[int, bool] = {}
var _complex_by_site: Dictionary[int, String] = {}
var _complex_members: Dictionary[String, Array] = {}
var _active_complexes: Dictionary[String, bool] = {}
var _activation_until: Dictionary[int, int] = {}
# A fixed-step check is sufficient. Only an expiry visits the outstanding activations.
var next_expiry_step: int = -1
var _levels := PackedByteArray()
var _counts: Array[int] = [0, 0, 0]
var _movement_updates: int
var _blocks_evaluated: int
var _membership_changes: int


func _init(blocks: Array, size: Vector2i, radii: Vector3i, player_cell: Vector2i) -> void:
	_width = size.x
	_bounds = Rect2i(Vector2i.ZERO, size)
	var map_radius := maxi(size.x, size.y) - 1
	_active_radius = clampi(radii.x, 0, map_radius)
	_retention_radius = clampi(radii.y, _active_radius, map_radius)
	_neighbourhood_radius = clampi(radii.z, _retention_radius, map_radius)
	_levels.resize(blocks.size())
	_levels.fill(Level.STRATEGIC)
	_counts[Level.STRATEGIC] = blocks.size()
	for block: Dictionary in blocks:
		# Forts and zoo grounds are part of their footprints, including outdoor blocks.
		var complex := str(block.get("fort", ""))
		if complex.is_empty(): complex = str(block.get("zoo", ""))
		if complex.is_empty(): complex = str(block.get("complex", ""))
		if complex.is_empty(): continue
		if not _complex_members.has(complex): _complex_members[complex] = []
		_complex_members[complex].append(int(block.id))
		_complex_by_site[int(block.id)] = complex
	move_player(player_cell)


func level_at(site: int) -> Level:
	return _levels[site] as Level


## Snapshot before any collective moves. Visit only the clipped neighbourhood,
## in row-major order independent of spatial insertion order and save history.
func occupied_neighbourhood(spatial: Dictionary) -> Array[int]:
	var sites: Array[int] = []
	if _counts[Level.NEIGHBOURHOOD] == 0: return sites
	for y in range(_neighbourhood_area.position.y, _neighbourhood_area.end.y):
		var row := y * _width
		for site in range(row + _neighbourhood_area.position.x, row + _neighbourhood_area.end.x):
			if _levels[site] == Level.NEIGHBOURHOOD and spatial.has(site):
				sites.append(site)
	return sites


## Only hysteresis and explicit deadlines cannot be derived from the current map.
func save_history() -> Dictionary:
	var retained := []
	for site in _radial_active:
		if not _active_area.has_point(Vector2i(site % _width, site / _width)):
			retained.append(site)
	retained.sort()
	var timed := []
	var sites := _activation_until.keys()
	sites.sort()
	for site: int in sites: timed.append([site, _activation_until[site]])
	return {"retained":retained, "timed":timed}


static func valid_history(history: Variant, size: int, step: int) -> bool:
	if not history is Dictionary: return false
	if history.is_empty(): return true # LEGACY
	for key in ["retained", "timed"]:
		if not history.get(key) is Array or history[key].size() > size: return false
		var previous := -1
		for entry in history[key]:
			var site = entry
			if key == "timed":
				if not entry is Array or entry.size() != 2: return false
				site = entry[0]
				var until = entry[1]
				if typeof(until) not in [TYPE_INT, TYPE_FLOAT] or until != int(until) or until <= step: return false
			if typeof(site) not in [TYPE_INT, TYPE_FLOAT] or site != int(site) or site <= previous or site >= size: return false
			previous = int(site)
	return true


## Restore before attaching the scheduler. Runtime radii still control retention.
func restore_history(history: Dictionary) -> void:
	var dirty: Dictionary[int, bool] = {}
	for id in history.get("retained", []):
		var site := int(id)
		if _retention_area.has_point(Vector2i(site % _width, site / _width)):
			_radial_active[site] = true
			dirty[site] = true
	if not dirty.is_empty(): _refresh(dirty)
	for request in history.get("timed", []):
		activate_until(int(request[0]), int(request[1]))


func diagnostics() -> Dictionary:
	return {
		"active": _counts[Level.ACTIVE],
		"neighbourhood": _counts[Level.NEIGHBOURHOOD],
		"strategic": _counts[Level.STRATEGIC],
		"movement_updates": _movement_updates,
		"blocks_evaluated": _blocks_evaluated,
		"membership_changes": _membership_changes,
		"active_complexes": _active_complexes.size(),
		"timed_activations": _activation_until.size(),
	}


func move_player(cell: Vector2i) -> void:
	if cell == _centre or not _bounds.has_point(cell): return
	if _bounds.has_point(_centre): _movement_updates += 1
	_centre = cell
	var active := _area(cell, _active_radius)
	var retention := _area(cell, _retention_radius)
	var neighbourhood := _area(cell, _neighbourhood_radius)
	var dirty: Dictionary[int, bool] = {}
	_add_difference(dirty, active, _active_area)
	_add_difference(dirty, _retention_area, retention)
	_add_difference(dirty, neighbourhood, _neighbourhood_area)
	_add_difference(dirty, _neighbourhood_area, neighbourhood)
	_active_area = active
	_retention_area = retention
	_neighbourhood_area = neighbourhood
	for site in dirty:
		var at := Vector2i(site % _width, site / _width)
		if active.has_point(at): _radial_active[site] = true
		elif not retention.has_point(at): _radial_active.erase(site)
	_refresh(dirty)


## Keep a site (and its complex) active through the interval before until_step.
func activate_until(site: int, until_step: int) -> void:
	var previous: int = _activation_until.get(site, -1)
	if site < 0 or site >= _levels.size() or until_step <= previous: return
	_activation_until[site] = until_step
	if next_expiry_step == -1 or until_step < next_expiry_step:
		next_expiry_step = until_step
	if previous == -1:
		var dirty: Dictionary[int, bool] = {site: true}
		_refresh(dirty)


func expire_activations(step: int) -> void:
	var dirty: Dictionary[int, bool] = {}
	next_expiry_step = -1
	for site in _activation_until:
		var until := _activation_until[site]
		if until <= step: dirty[site] = true
		elif next_expiry_step == -1 or until < next_expiry_step: next_expiry_step = until
	for site in dirty:
		_activation_until.erase(site)
	if not dirty.is_empty(): _refresh(dirty)


func _area(cell: Vector2i, radius: int) -> Rect2i:
	var extent := Vector2i(radius, radius)
	return _bounds.intersection(Rect2i(cell - extent, 2 * extent + Vector2i.ONE))


func _add_difference(dirty: Dictionary[int, bool], area: Rect2i, excluded: Rect2i) -> void:
	var overlap := area.intersection(excluded)
	if not overlap.has_area():
		_add_strip(dirty, area.position.x, area.end.x, area.position.y, area.end.y)
		return
	_add_strip(dirty, area.position.x, area.end.x, area.position.y, overlap.position.y)
	_add_strip(dirty, area.position.x, area.end.x, overlap.end.y, area.end.y)
	_add_strip(dirty, area.position.x, overlap.position.x, overlap.position.y, overlap.end.y)
	_add_strip(dirty, overlap.end.x, area.end.x, overlap.position.y, overlap.end.y)


func _add_strip(dirty: Dictionary[int, bool], left: int, right: int, top: int, bottom: int) -> void:
	if left == right: return
	for y in range(top, bottom):
		for x in range(left, right):
			dirty[y * _width + x] = true


func _is_source(site: int) -> bool:
	return _radial_active.has(site) or _activation_until.has(site)


func _refresh(dirty: Dictionary[int, bool]) -> void:
	var complexes: Dictionary[String, bool] = {}
	for site in dirty:
		if _complex_by_site.has(site): complexes[_complex_by_site[site]] = true
	for complex in complexes:
		var members := _complex_members[complex]
		var active := false
		for site: int in members:
			if _is_source(site):
				active = true
				break
		if active == _active_complexes.has(complex): continue
		if active: _active_complexes[complex] = true
		else: _active_complexes.erase(complex)
		for site: int in members:
			dirty[site] = true

	_blocks_evaluated += dirty.size()
	for site in dirty:
		var level := Level.STRATEGIC
		if _is_source(site) or _active_complexes.has(_complex_by_site.get(site, "")):
			level = Level.ACTIVE
		elif _neighbourhood_area.has_point(Vector2i(site % _width, site / _width)):
			level = Level.NEIGHBOURHOOD
		var previous := _levels[site]
		if previous == level: continue
		_levels[site] = level
		_counts[previous] -= 1
		_counts[level] += 1
		_membership_changes += 1
		if previous == Level.NEIGHBOURHOOD: left_neighbourhood.emit(site)
		if previous == Level.STRATEGIC: left_strategic.emit(site)
		if previous == Level.ACTIVE or level == Level.ACTIVE:
			active_changed.emit(site, level == Level.ACTIVE)
