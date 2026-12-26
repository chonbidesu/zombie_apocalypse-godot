extends RefCounted

var _buckets: Dictionary[int, Array] = {}
var _due: Dictionary[int, int] = {}
const EMPTY: Array = []


func clear() -> void:
	_buckets.clear()
	_due.clear()


func due_step(actor_id: int) -> int:
	return _due.get(actor_id, -1)


func cancel(actor_id: int) -> void:
	var step := due_step(actor_id)
	if step < 0: return
	var bucket := _buckets[step]
	bucket.erase(actor_id)
	if bucket.is_empty(): _buckets.erase(step)
	_due.erase(actor_id)


## Reserve no earlier than the actor's own deadline. Ordinary turns still use add().
func next_slot(actor_id: int, earliest: int, limit: int) -> int:
	var step := earliest
	var existing := due_step(actor_id)
	while step != existing and _buckets.has(step) and _buckets[step].size() >= limit:
		step += 1
	return step


func add(actor_id: int, due_step: int) -> void:
	if _due.has(actor_id):
		if _due[actor_id] == due_step: return
		cancel(actor_id)
	_due[actor_id] = due_step
	if _buckets.has(due_step):
		_buckets[due_step].append(actor_id)
	else:
		_buckets[due_step] = [actor_id]


func take(step: int) -> Array:
	if not _buckets.has(step):
		return EMPTY
	var bucket: Array = _buckets[step]
	_buckets.erase(step)
	for actor_id: int in bucket: _due.erase(actor_id)
	bucket.sort()
	return bucket
