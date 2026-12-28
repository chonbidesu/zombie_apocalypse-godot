extends "res://tests/survivor_opportunities.gd"
## Use the Stage 10 builder, legality checks, six-hour script and result fields.
const Campaign = preload("res://tests/npc_behaviour_diagnostic.gd")
var current: Probe
var policy := Fixture.BehaviourPolicy.ORIGINAL


class Probe extends Campaign.Observer:
	var trace := []
	var spent := 0
	var commands := {}
	var illegal := false
	var last_commit := {}

	func setup(seed_value: int, jobs: Array, zombies: int, kind: String) -> void:
		Fixture.setup_city(self, seed_value, jobs, zombies, kind)

	func begin(hybrid: bool, radii: Vector3i) -> void:
		Fixture.begin_city(self, hybrid, radii)
		prepare()

	func execute(a: Dictionary, command: String, target_id: int = -1, data: Dictionary = {}) -> void:
		Fixture.record_action(self, a, command, target_id, data)
		super.execute(a, command, target_id, data)


func create_fixture():
	current = Probe.new()
	current.behaviour_policy = policy
	return current


func trial(scenario: String, seed_value: int, schedule: String) -> Dictionary:
	var result := super.trial(scenario, seed_value, schedule)
	if result.is_empty(): return {}
	var row := current.sample()
	if row.has("error"):
		push_error(row.error)
		return {}
	result.policy = Fixture.BehaviourPolicy.find_key(policy)
	result.behaviour = row.behaviour
	return result


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not Fixture.BehaviourPolicy.has(args[0]):
		push_error("Expected ORIGINAL or REVISED")
		quit(1)
		return
	policy = Fixture.BehaviourPolicy[args[0]]
	super._initialize()
