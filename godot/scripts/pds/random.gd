extends RefCounted
## PdsRandom v1. Stateless unsigned 32-bit mix, with products below 2^63.
## Physical keys and stable tokens only. No calls into the world's RNG.
const VERSION := 1
const MASK := 0xffffffff
enum Purpose { RANK = 1, START, SHARE }


static func _mix(x: int) -> int:
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & MASK
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & MASK
	return x ^ (x >> 16)


static func draw(world: int, step: int, physical: int, faction: int, purpose: int, ordinal: int) -> int:
	var x := _mix((world & MASK) ^ 0x9e3779b9)
	x = _mix(x ^ ((world >> 32) & MASK))
	x = _mix(x ^ (step & MASK))
	x = _mix(x ^ ((step >> 32) & MASK))
	x = _mix(x ^ physical)
	x = _mix(x ^ faction)
	return _mix(_mix(x ^ purpose) ^ ordinal)


static func rank(world: int, key: int, id: int) -> int:
	# Game generation caps the roster at 6,000. Resolve ties by stable ID.
	return (draw(world, 0, key, 0, Purpose.RANK, id) << 16) | id


static func share(total: int, n: int, population: int, roll: int) -> int:
	if n == population: return total
	var numerator := total * n
	@warning_ignore("integer_division")
	return numerator / population + int(roll * population < ((numerator % population) << 32))
