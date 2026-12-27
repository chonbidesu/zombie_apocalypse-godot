extends SceneTree
## Equal opportunities for structural repair, isolated from changing attack
## rates in Malton. The toolbox arm is a separate equipment sensitivity test.

const Experiment = preload("res://tests/starting_xp_trial.gd")
const Levels = preload("res://scripts/simulation_levels.gd")
const Suburbs = preload("res://scripts/suburb_index.gd")
const DAYS := 5


func _initialize() -> void:
	for mode in ["HYBRID", "LEGACY"]:
		for world_seed in [4815, 23, 307]:
			for policy in ["control", "random200", "random200_tools"]:
				if not _run(mode, world_seed, policy):
					quit(1)
					return
	quit(0)


func _run(mode: String, world_seed: int, policy: String) -> bool:
	var sim := Experiment.Trial.new()
	sim.configure_simulation_levels(Levels.Mode.HYBRID if mode == "HYBRID" else Levels.Mode.LEGACY)
	var error := sim.start(world_seed, "Private", {"mode":"random", "width":20, "height":20,
		"malls":0, "forts":0, "zoos":0, "survivors":80, "zombies":0,
		"counts":{"hospital":20, "necrotech_lab":20, "warehouse":28, "factory":28,
			"auto_repair":18, "police_department":18, "fire_station":20, "office":70}})
	if not error.is_empty():
		push_error(error)
		return false
	var ruins := 0
	for b: Dictionary in sim.blocks:
		if b.type not in ["hospital", "necrotech_lab"]: continue
		ruins += 1
		b.ruin = 3
		b.ruined_at = sim.minute - 3 * 1440
		b.ransack_hits = 5
	sim.prepare("random200" if policy == "random200_tools" else policy)
	var tools := 0
	if policy == "random200_tools":
		for a: Dictionary in sim.actors:
			if a.id > 0 and a.xp > 0:
				sim.give_item(a, "toolbox")
				tools += 1
	var index := Suburbs.new()
	index.rebuild(sim)
	for day in range(1, DAYS + 1):
		sim.advance_steps(sim.DAY_STEPS)
		var errors := sim.audit()
		errors.append_array(sim.population_errors())
		var row := sim.sample(index, day)
		if not errors.is_empty() or ruins != 40 or row.ruins + row.ever_repaired != ruins \
				or row.ever_repaired != row.events.get("ruin_repairs", 0):
			push_error("Invalid reclamation trial " + str(errors))
			return false
		var secured := 0
		var occupied := 0
		for site in sim.repaired:
			if sim.barricade_strength(sim.blocks[site]) >= 10: secured += 1
			if sim.occupants(sim.blocks[site], true).any(func(a): return a.id > 0 and a.human and not a.down):
				occupied += 1
		print(JSON.stringify({"seed":world_seed, "mode":mode, "policy":policy, "day":day,
			"initial_ruins":ruins, "opening_toolboxes":tools, "grants":sim.grants,
			"builders":row.constructors, "equipped":row.equipped_constructors,
			"repairs":row.ever_repaired, "repair_ap":row.events.get("repair_ap", 0),
			"repaired_strength_10_plus":secured, "repaired_occupied":occupied, "remaining":row.ruins}))
	return true
