extends SceneTree
## Headless balance report. Pass a save path or a Malton seed and optionally
## the number of further days. All advances are in memory on a private owner.

const Sim = preload("res://scripts/simulation.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Registry = preload("res://scripts/population_registry.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 2 or (args.size() == 2 and (not args[1].is_valid_int() or int(args[1]) < 0)):
		push_error("Expected [save path or Malton seed] [additional days]")
		quit(1)
		return
	var source := args[0] if not args.is_empty() else "4815"
	var days := int(args[1]) if args.size() == 2 else 0
	var s := Sim.new()
	s.configure_simulation_levels(Levels.Mode.HYBRID)
	var error := s.start(int(source), "Private", {"mode":"malton"}) if source.is_valid_int() else s.load_from(source)
	if not error.is_empty():
		push_error(error)
		quit(1)
		return
	for day in days + 1:
		if day > 0: s.advance_steps(Sim.DAY_STEPS)
		if not _report(s):
			push_error("Suburb totals or membership failed validation")
			quit(1)
			return
	quit(0)


func _report(s: Sim) -> bool:
	var index := s.strategic.index
	var summary := {"world":s.world_title, "seed":str(s.world_seed), "minute":s.minute,
		"classifications":{}, "suburbs":index.regions.size()}
	var totals := ["area", "buildings", "ruins", "ransacked", "repair_ap", "held_safehouses",
		"vsb_entries", "connected_refuges", "heavy", "powered_resources", "constructors",
		"equipped_constructors", "running_constructors", "ransackers", "technicians",
		"revival_capacity", "arrivals", "departures", "total", "seeking"] + Registry.COUNT_KEYS
	for key in totals: summary[key] = 0
	var started := Time.get_ticks_usec()
	var rows := []
	for region in index.regions:
		var row := s.suburb_statistics(region.sites[0])
		for key in totals: summary[key] += row[key]
		var bands: Dictionary = summary.classifications
		bands[row.classification] = bands.get(row.classification, 0) + 1
		rows.append(row)
	summary.report_us = Time.get_ticks_usec() - started
	if summary.area != s.blocks.size() or summary.arrivals != summary.departures or not s.population_errors().is_empty():
		return false
	var counts := s.population_registry.counts()
	for key in counts:
		if summary[key] != counts[key]: return false
	for row in rows: print(JSON.stringify(row))
	print(JSON.stringify(summary))
	return true
