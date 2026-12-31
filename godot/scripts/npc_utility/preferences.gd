extends RefCounted
## REVISED survivor decisions only. Each preference occupies two independent
## bits of the same identity hash. No RNG draws, mutable cache or save fields.
enum Trait { RISK, SESSION, RESERVE, COMBAT, CARE, WHACK, STOCK, HOME, MIGRATE, REVIVAL, DEFENCE }


static func profile(s, a: Dictionary) -> int:
	return hash([s.world_seed, int(a.id), a.job])


static func level(s, a: Dictionary, axis: Trait) -> int:
	var value := (profile(s, a) >> (2 * axis)) & 3
	# A modest occupational bias, never a qualification or a fixed role.
	match axis:
		Trait.COMBAT:
			if a.job in ["Private", "Firefighter", "Police Officer"]: value += 1
		Trait.CARE:
			if a.job in ["Doctor", "Medic"]: value += 1
		Trait.REVIVAL:
			if a.job in ["NecroTech Lab Assistant", "Scientist"]: value += 1
		Trait.DEFENCE:
			if a.job in ["Engineer", "Volunteer", "Guard"]: value += 1
	return mini(3, value)


static func reserve(s, a: Dictionary, minimum: int) -> int:
	return minimum + maxi(0, level(s, a, Trait.RESERVE) - 1)


static func session_size(s, a: Dictionary) -> int:
	return 36 + 2 * level(s, a, Trait.SESSION)


static func strikes(s, a: Dictionary) -> int:
	return s.ApSessions.MAX_STRIKES - 3 + level(s, a, Trait.COMBAT)


static func migrate_ap(s, a: Dictionary, here: Dictionary) -> int:
	var attachment := level(s, a, Trait.HOME) if a.home == here.id else 0
	return 18 + attachment + 3 - level(s, a, Trait.MIGRATE)


static func service_margin(s, a: Dictionary, minimum: int) -> int:
	return reserve(s, a, minimum) + 3 - level(s, a, Trait.REVIVAL)
