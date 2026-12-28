extends SceneTree
## Positive controls for rare transitions in the B0 observer.
const Trials = preload("res://tests/npc_behaviour_opportunities.gd")
const Sim = preload("res://scripts/simulation.gd")
const Policy = Sim.BehaviourPolicy
var checks := 0
var failures := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var s := Sim.new()
	check(s.behaviour_policy == Policy.ORIGINAL, "Original default")
	for policy in Policy.values():
		s.behaviour_policy = policy
		for mode in Sim.SimulationLevels.Mode.values():
			s.configure_simulation_levels(mode)
			check(s.behaviour_policy == policy, "Policy independent of mode")
	for hybrid in [false, true]:
		recovery(hybrid)
		treatment(hybrid)
		funding(hybrid)
	print("NPC behaviour checks %d, failures %d" % [checks, failures])
	quit(int(failures > 0))


func fixture(jobs: Array, zombies := 0) -> Trials.Probe:
	var s := Trials.Probe.new()
	s.setup(23, jobs, zombies, "necrotech_lab")
	# Keep the actors available for explicit, legal commands in these controls.
	for a in s.actors: a.next_think = s.now() + 1000
	return s


func recovery(hybrid: bool) -> void:
	var s := fixture(["Private"])
	var a: Dictionary = s.actors[1]
	a.ap = 49
	s.begin(hybrid, Vector3i.ZERO)
	s.opportunity(a)
	s._begin_npc_recovery(a)
	s.advance(30)
	var row := s.sample()
	check(not row.has("error"), "Capped grant audit")
	var g: Dictionary = s.records[1].group
	check(g.earned_ap == 1 and g.capped_ap == 1 and a.ap == 50, "Partial sleep grant")
	check(g.unused_end_ap == 49 and not g.has("unsafe_ends"), "Safe session end")
	var idle := fixture(["Firefighter"])
	var worker: Dictionary = idle.actors[1]
	idle.begin(hybrid, Vector3i.ZERO)
	idle.advance(10)
	check(idle._try(worker, "equip", -1, {"uid":worker.equipped}), "Free unequip")
	idle.advance(20)
	var sample := idle.sample()
	var stats: Dictionary = sample.behaviour[idle.records[1].key]
	check(stats.cap_steps == 300 and stats.idle_cap_steps == 290, "Free action cooldown excluded")
	check(stats.capped_ap == 1 and stats.unused_ap == 50 and stats.spent_ap == 0, "No invented AP")


func treatment(hybrid: bool) -> void:
	var s := fixture(["NecroTech Lab Assistant"], 1)
	var a: Dictionary = s.actors[1]
	var z: Dictionary = s.actors[2]
	var b := s.current_block(a)
	b.generator = true
	b.generator_hp = Sim.C.GENERATOR_HP
	b.fuel_until = s.minute + 100
	a.human_skills.append_array(["lab_experience", "necronet"])
	z.wants_revive = true
	z.inside = true
	z.zombie_skills.append("brain_rot")
	s.begin(hybrid, Vector3i.ZERO)
	check(s.form(z) == "seeker", "Standing seeker")
	check(s._try(a, "manufacture"), "Powered manufacture")
	s.advance(1)
	check(s._try(a, "drop", -1, {"uid":s.item_kind(a, "dna_extractor").uid}), "Discard scanner")
	s.advance(1)
	check(s._try(a, "revive", 2), "Legal Brain Rot injection")
	var before := s.sample()
	check(before.necrotech.tech_steps == 20 and before.necrotech.empty_steps == 0, "Stock held until injection")
	var g: Dictionary = before.behaviour[s.records[1].key]
	check(g.ap_manufacture == 20 and g.ap_revive == 10 and g.spent_ap == 30, "Actual variable prices")
	check(g.made_syringe == 1 and g.syringes_consumed == 1 and not g.has("retained_syringe"), "Syringe lifecycle")
	check(g.dropped_dna_extractor == 1 and not g.has("retained_dna_extractor"), "Extractor disposal")
	check(s.form(z) == "revivifying" and before.returns == 0, "Injection is not a stand")
	s._schedule_npc(z, s.clock_step + 1000)
	s.advance(5)
	check(s._try(z, "stand"), "Stand after treatment")
	var after := s.sample()
	check(after.necrotech.tech_steps == 70 and after.necrotech.empty_steps == 50, "Count stockout time from injection")
	var patient: Dictionary = after.behaviour[s.records[2].key]
	check(patient.patient_stands == 1 and patient.patient_safe == 1, "Single safe return")
	check(after.returns == 1 and after.revivifying == 0 and not s.illegal, "Lifecycle audit")


func funding(hybrid: bool) -> void:
	var s := fixture(["Doctor", "Firefighter"])
	var a: Dictionary = s.actors[1]
	var t: Dictionary = s.actors[2]
	t.hp = 25
	a.xp = s.skill_cost(a, "free_running") - 5
	if s.item_kind(a, "first_aid_kit").is_empty(): s.give_item(a, "first_aid_kit")
	s.begin(hybrid, Vector3i.ZERO)
	s.opportunity(a)
	check(s._try(a, "heal", t.id), "Heal another survivor")
	s.advance(3)
	check(s.npc_planner.train(s, a), "Buy funded skill")
	var row := s.sample()
	var key: String = s.records[1].key
	var g: Dictionary = row.behaviour[key]
	check(g.heal_opportunity == 1 and g.ap_heal == 1 and g.xp == 5, "Opportunity and outcome")
	check(g.people_funded == 1 and g.funded_bought == 1 and g.delay_steps == 30, "Funding time")
	check(g.xp_per_ap == 5 and g.xp_per_survivor_day == 2400, "Exact exposure denominators")
	s.advance(1)
	check(s._try(a, "leave"), "Exit before recovery")
	s._begin_npc_recovery(a)
	s.die(a)
	check(s.form(a) == "downed" and s.records[1].key.ends_with("/downed"), "Death before seeking")
	var final_row := s.sample()
	var previous: Dictionary = final_row.behaviour[key]
	check(previous.outside_deaths == 1 and previous.unsafe_ends == 1, "Unsafe recovery and subsequent death")
