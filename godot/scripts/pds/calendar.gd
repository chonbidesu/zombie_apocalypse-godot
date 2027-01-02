extends RefCounted
## PdsCalendar. Stage 2 only issues local stub tickets. No clock dispatch.
const Registry = preload("res://scripts/population_registry.gd")
var tickets := {} # ID -> (generation, earliest step)
var buckets := {} # step -> ID -> generation
var steps := PackedInt64Array()


func cancel(id: int) -> void:
	if not tickets.has(id): return
	var due: int = tickets[id][1]
	tickets.erase(id)
	buckets[due].erase(id)
	if buckets[due].is_empty():
		buckets.erase(due)
		steps.remove_at(steps.bsearch(due))


func attach_local(m: Dictionary, generation: int, step: int) -> void:
	if m.parked or m.state == Registry.State.DORMANT: return
	var due := maxi(maxi(step + 1, m.think), maxi(m.busy, m.ready))
	if not buckets.has(due):
		buckets[due] = {}
		steps.insert(steps.bsearch(due), due)
	buckets[due][m.id] = generation
	tickets[m.id] = [generation, due]


func valid(id: int, ticket: Array) -> bool:
	return tickets.has(id) and tickets[id] == ticket
