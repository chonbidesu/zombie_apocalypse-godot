extends SceneTree
## Paired 90-minute runs, identical map, actor records, supplies and initial RNG.
const Fixture = preload("res://tests/neighbourhood_fixture.gd")
const SCENARIOS := ["defended_hospital", "breached_safehouse", "revive_point", "ruined_building", "mixed_occupants"]
const SEEDS := [4815, 23, 41, 79, 113, 127, 173, 191, 211, 251, 283, 313,
	353, 397, 409, 443, 461, 487, 521, 557, 577, 599, 619, 653]
const MINUTES := 90
var failed := false


func _initialize() -> void:
	for scenario in SCENARIOS:
		var reference := {}
		for hybrid in [false, true]:
			var totals := {}
			for seed_value in SEEDS:
				var s := Fixture.new()
				_prepare(s, scenario, seed_value)
				s.begin(hybrid)
				var start := Time.get_ticks_usec()
				s.advance(MINUTES)
				var elapsed := Time.get_ticks_usec() - start
				var row := _result(s)
				row["wall_us"] = elapsed
				if s.illegal or not s.population_errors().is_empty() or (hybrid and (
						s.turns > 0 or s.neighbourhood.actions != row.actions)) or (not hybrid and s.turns == 0):
					push_error("Invalid comparison %s/%s/%d" % [scenario, hybrid, seed_value])
					failed = true
				for key in row: totals[key] = totals.get(key, 0) + row[key]
				row.merge({"scenario":scenario, "seed":seed_value, "mode":"HYBRID" if hybrid else "LEGACY",
					"minutes":MINUTES, "interval":s.neighbourhood.interval_minutes if hybrid else 0, "commands":s.commands})
				print(JSON.stringify(row))
			for key in totals: totals[key] = snappedf(float(totals[key]) / SEEDS.size(), 0.01)
			print("MEAN ", scenario, " ", "HYBRID" if hybrid else "LEGACY", " ", totals)
			if hybrid: _compare(scenario, reference, totals)
			else: reference = totals
	quit(1 if failed else 0)


# Broad regression checks for the measured cohort, not gameplay targets.
func _compare(scenario: String, reference: Dictionary, actual: Dictionary) -> void:
	var matches := false
	match scenario:
		"revive_point":
			matches = actual.revivals == reference.revivals and actual.revivals == 1 and actual.human_hp == reference.human_hp
		"ruined_building":
			matches = actual.powered == 1 and actual.ruin == 0 and actual.wall == reference.wall
		_:
			matches = reference.attacks > 0 and absf(actual.attacks - reference.attacks) <= 0.30 * reference.attacks \
				and absf(actual.deaths - reference.deaths) <= 1.0
	if not matches:
		push_error("Scenario outcomes diverged in " + scenario)
		failed = true


func _prepare(s: Fixture, scenario: String, seed_value: int) -> void:
	match scenario:
		"defended_hospital":
			s.setup(seed_value, ["Firefighter", "Doctor", "Private"], 4, "hospital")
			var b: Dictionary = s.blocks[Fixture.SITE]
			s.set_barricade_strength(b, 7)
			b.generator = true
			b.fuel_until = s.minute + 600
			s.actors[1].human_skills.append("construction")
			s.actors[1].hp = 32
			s.actors[2].human_skills.append_array(["first_aid", "surgery"])
		"breached_safehouse":
			s.setup(seed_value, ["Police Officer", "Firefighter"], 3, "warehouse")
			s.blocks[Fixture.SITE].doors = false
			s.actors[1].hp = 31
			s.actors[3].inside = true
		"revive_point":
			s.setup(seed_value, ["NecroTech Lab Assistant"], 2, "cemetery")
			s.set_graffiti(s.blocks[Fixture.SITE], "Revive point", true)
			s.actors[1].human_skills.append("lab_experience")
			s.give_item(s.actors[1], "syringe")
			for id in [2, 3]:
				var z: Dictionary = s.actors[id]
				z.wants_revive = true
				z.original_human = true
				z.prefers_undead = false
				z.human_skills = ["free_running"]
		"ruined_building":
			s.setup(seed_value, ["Firefighter"], 0, "bank")
			var b: Dictionary = s.blocks[Fixture.SITE]
			b.ruin = 3
			b.ruined_at = s.minute - 2 * 1440
			b.ransack_hits = 5
			var a: Dictionary = s.actors[1]
			a.human_skills.append("construction")
			for kind in ["toolbox", "portable_generator", "fuel_can"]: s.give_item(a, kind)
		"mixed_occupants":
			s.setup(seed_value, ["Private", "Medic", "Firefighter"], 2, "office")
			s.set_barricade_strength(s.blocks[Fixture.SITE], 5)
			s.actors[1].hp = 25
			s.actors[4].hp = 22
			for id in [4, 5]:
				s.actors[id].inside = true
				s.actors[id].zombie_skills.append_array(["neck_lurch", "rend_flesh", "infectious_bite"])


func _result(s: Fixture) -> Dictionary:
	var b: Dictionary = s.blocks[Fixture.SITE]
	var hp := 0
	var inside := 0
	for a: Dictionary in s.actors:
		if a.id == 0 or not a.human: continue
		hp += int(a.hp)
		if not a.down and a.inside and s.current_block(a).id == b.id: inside += 1
	return {"turns":s.turns, "actions":s.metrics.npc_actions, "ap":s.spent, "attacks":s.metrics.attacks,
		"deaths":s.metrics.deaths, "revivals":s.metrics.revivals, "human_hp":hp, "defenders":inside,
		"wall":s.barricade_strength(b), "powered":int(s.powered(b)), "ruin":b.ruin, "doors":int(s.doors_closed(b))}
