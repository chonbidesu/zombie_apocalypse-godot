extends SceneTree
## Matched opportunities, independent RNG streams. These artificial starting
## conditions test access to work, not the frequency of those conditions.
const Fixture = preload("res://tests/neighbourhood_fixture.gd")
const SCHEDULES := {
	"LEGACY": Vector3i.ZERO, "ACTIVE": Vector3i(15, 15, 15),
	"NEIGHBOURHOOD": Fixture.RADII, "STRATEGIC": Vector3i.ZERO, "STRATEGIC_60": Vector3i.ZERO}
const CASES := ["contact", "street", "empty_pistol", "pipe", "funded", "builder", "sample",
	"lab_due", "lab_deferred", "patient", "adjacent_patient", "remembered_patient",
	"live_untagged", "live_tagged"]
const MINUTES := 360


func _initialize() -> void:
	for scenario in CASES:
		for seed_value in [23, 307, 4815]:
			for schedule in SCHEDULES:
				var row := trial(scenario, seed_value, schedule)
				if row.is_empty():
					push_error("Invalid trial %s/%d/%s" % [scenario, seed_value, schedule])
					quit(1)
					return
				print(JSON.stringify(row))
	quit(0)


func create_fixture():
	return Fixture.new()


func trial(scenario: String, seed_value: int, schedule: String) -> Dictionary:
	var s = create_fixture()
	var live := scenario.begins_with("live_")
	var medical := live or scenario in ["sample", "lab_due", "lab_deferred"] or scenario.ends_with("patient")
	var opponent := live or scenario in ["contact", "street", "sample"] or scenario.ends_with("patient")
	var job := "NecroTech Lab Assistant" if medical else ("Private" if scenario == "empty_pistol" else "Firefighter")
	s.setup(seed_value, [job], int(opponent), "necrotech_lab" if medical else "hospital")
	var a: Dictionary = s.actors[1]
	var site: Dictionary = s.blocks[Fixture.SITE]
	a.prefers_undead = false
	a.next_trip = s.minute if scenario == "lab_due" else s.minute + MINUTES + 1
	if scenario == "pipe": s.give_item(a, "length_of_pipe")
	if scenario == "funded": a.xp = s.skill_cost(a, "free_running") + s.skill_cost(a, "construction")
	if scenario == "builder": a.human_skills.append_array(["free_running", "construction"])
	if scenario == "empty_pistol": s.item_kind(a, "pistol").ammo = 0
	if medical and scenario != "sample" and not live: a.human_skills.append("lab_experience")
	if live:
		# Same lone hostile at an accessible VSB shelter. Only the current
		# sample changes. No diagnostic of a former human or revival wish.
		var z: Dictionary = s.actors[2]
		z.wants_revive = false
		z.prefers_undead = true
		z.human_skills = []
		if scenario == "live_tagged": z.tagged_until = s.minute + MINUTES + 1
		s.set_barricade_strength(site, 10)
	elif opponent:
		var z: Dictionary = s.actors[2]
		# Hold the opportunity in place without waking a siege or chasing a courier.
		z.next_think = s.now() + MINUTES + 1
		z.busy_until = z.next_think
		z.inside = scenario == "contact"
		z.wants_revive = medical
		z.prefers_undead = not medical
		if medical:
			z.human_skills = ["free_running"]
			var distance := 0 if scenario == "patient" else (3 if scenario == "remembered_patient" else 1)
			z.x += distance
			if scenario != "sample":
				s.give_item(a, "syringe")
				var marker: Dictionary = s.current_block(z)
				s.set_graffiti(marker, "Revive point", true)
				a.npc_known_markers = [marker.id]
				if distance == 0: a.inside = false
	s.begin(schedule != "LEGACY", SCHEDULES[schedule])
	if schedule == "STRATEGIC_60": s.strategic.interval_minutes = 60
	var start: int = s.clock_step
	s.advance(MINUTES)
	if s.illegal or not s.population_errors().is_empty() or (not live and not a.human): return {}
	var first := {}
	var counts := {}
	for action in s.trace:
		if action[1] != a.id: continue
		var command: String = action[2]
		counts[command] = counts.get(command, 0) + 1
		if not first.has(command): first[command] = (action[0] - start) / 10.0
	return {"case":scenario, "schedule":schedule, "seed":seed_value, "first_min":first,
		"human":a.human, "hp":a.hp, "inside":a.inside,
		"commands":counts, "xp_left":a.xp, "purchases":a.npc_purchases, "strength":s.barricade_strength(site),
		"stocked":not s.item_kind(a, "syringe").is_empty(), "injections":s.metrics.revivals}
