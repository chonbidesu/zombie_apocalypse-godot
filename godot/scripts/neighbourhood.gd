extends "res://scripts/collective_actions.gd"
## Schedule the occupied neighbourhood and its short follow-up rounds.

var interval_minutes: int = clampi(int(ProjectSettings.get_setting(
	"simulation/levels/neighbourhood_interval_minutes", 15)), 10, 30):
	set(value):
		interval_minutes = clampi(value, 10, 30)
		_pending.clear()


func next_step(minute: int) -> int:
	return _next_round(minute, minute - minute % interval_minutes + interval_minutes)


func tick(s) -> void:
	if s.clock_step % CONTACT_STEPS != 0: return
	var sites: Array[int] = []
	if s.minute % interval_minutes == 0:
		_pending.clear()
		sites = s.simulation_levels.occupied_neighbourhood(s.spatial)
	elif not _pending.is_empty():
		for site in _pending:
			if _pending[site] == s.clock_step: sites.append(site)
		sites.sort()
	else:
		return
	for site in sites:
		_pending.erase(site)
		var delay := resolve_block(s, site)
		# A walk alone cannot schedule another block. All follow-ups end
		# at the next neighbourhood assessment.
		if delay > 0 and s.minute % interval_minutes + delay / CONTACT_STEPS < interval_minutes:
			_pending[site] = s.clock_step + delay
