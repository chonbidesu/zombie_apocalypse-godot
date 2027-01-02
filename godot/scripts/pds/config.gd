extends RefCounted
## PdsConfig. Isolated model profiles only.
const Catalog = preload("res://scripts/catalog.gd")
const PROTOCOL := "audit-v1"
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
	var through: String = options.get("--through", "")
	if options.get("--scenario") != "pds" or through not in ["1", "2"]: return {}
	if options.get("--suite") != "model": return {}
	var profile: String = options.get("--case", "contract" if through == "1" else "model")
	if through == "1" and profile not in ["contract", "probe"]: return {}
	if through == "2" and profile not in ["ledger", "model"]: return {}
	if Catalog.CLOCK_STEPS_PER_MINUTE != STEPS_PER_MINUTE \
			or Catalog.RECOVERY_MINUTES * STEPS_PER_MINUTE != AP_STEPS \
			or 1440 * STEPS_PER_MINUTE != DAY_STEPS: return {}
	var config := {"case": profile, "seed": SEED, "protocol": PROTOCOL, "through": through}
	config.make_read_only()
	return config
