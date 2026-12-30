extends "res://tests/npc_shelter_test.gd"
## The same opening before and after the B8 balance changes. Output is observational.
## The 60-minute variant changes only this fixture's strategic assessment.
func _initialize() -> void:
	for schedule in ["legacy", "active", "neighbourhood", "strategic", "strategic60"]:
		for scenario in ["bare", "breach", "siege", "approach"]:
			var solo: bool = scenario in ["bare", "breach"]
			for seed_value in range(1, 9):
				var s := _fixture(["Firefighter"] if solo else ["Volunteer", "Medic"], 2)
				s.rng.seed = seed_value
				s.world_seed = seed_value
				# Keep wandering attackers away from the player's active tile.
				s.player().y = s.height - 1
				var home := _building(s, 8, "hospital", 0 if solo else 6)
				var a: Dictionary = s.actors[1]
				if solo:
					_building(s, 9, "office", 8)
					a.ap = 4
					a.hp = 24
					if scenario == "breach":
						for z in s.actors.slice(2): z.inside = true
					else:
						home.generator = true
						home.fuel_until = s.minute + 1440
						for z in s.actors.slice(2): z.x = 7
				elif scenario == "approach":
					# Same attackers, starting a block away and drawn by light.
					home.generator = true
					home.fuel_until = s.minute + 1440
					for z in s.actors.slice(3): z.x = 9
				var mode: String = "strategic" if schedule == "strategic60" else schedule
				_start(s, mode)
				if schedule == "strategic60": s.strategic.interval_minutes = 60
				var start := s.clock_step
				s.advance(720)
				_audit(s, mode)
				var first := -1
				var first_command := ""
				var human_ap := 0
				var undead_ap := 0
				for action in s.trace:
					if action[1] <= (1 if solo else 2):
						if first < 0:
							first = action[0] - start
							first_command = action[2]
						human_ap += action[8]
					else: undead_ap += action[8]
				print(JSON.stringify({"schedule":schedule, "scenario":scenario, "seed":seed_value,
					"first_steps":first, "first_command":first_command, "opening_survivors_ap":human_ap,
					"opening_zombies_ap":undead_ap, "commands":s.commands,
					"standing":s.actors.slice(1).filter(func(t): return t.human and not t.down).size(),
					"escaped":a.inside and a.human and not a.down and a.x == 9,
					"wall":s.barricade_strength(home), "ruin":home.ruin}))
	print("Cooperation trials %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
