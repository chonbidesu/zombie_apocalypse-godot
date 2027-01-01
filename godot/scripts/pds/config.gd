extends RefCounted
## PdsConfig. Stage 1 has one frozen profile and no simulation coefficients.
const Catalog = preload("res://scripts/catalog.gd")
const PROTOCOL := "audit-v1"
const THROUGH := "1"
const SEED := 731021
const STEPS_PER_MINUTE := 10
const AP_STEPS := 300
const DAY_STEPS := 14400
const PROBE_ITERATIONS := 100000
const REPETITIONS := 5
const MODES := ["plain", "disabled", "counts", "trace"]


static func parse(args: PackedStringArray) -> Dictionary:
	var options := {}
	for arg in args:
		var pair := arg.split("=", true)
		if pair.size() != 2 or pair[0] not in ["--scenario", "--suite", "--through", "--case"]:
			return {}
		if options.has(pair[0]) or pair[1].is_empty(): return {}
		options[pair[0]] = pair[1]
	if options.get("--scenario") != "pds" or options.get("--through") != THROUGH: return {}
	if options.get("--suite") != "model": return {}
	var profile: String = options.get("--case", "contract")
	if profile not in ["contract", "probe"]: return {}
	if Catalog.CLOCK_STEPS_PER_MINUTE != STEPS_PER_MINUTE \
			or Catalog.RECOVERY_MINUTES * STEPS_PER_MINUTE != AP_STEPS \
			or 1440 * STEPS_PER_MINUTE != DAY_STEPS: return {}
	var config := {"case": profile, "seed": SEED, "protocol": PROTOCOL, "through": THROUGH}
	config.make_read_only()
	return config
