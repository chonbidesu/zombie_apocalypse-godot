extends RefCounted

var _buckets: Dictionary[int, Array] = {}
var _due: Dictionary[int, int] = {}
# One sorted entry per nonempty bucket, independent of its actor ordering.
var _steps := PackedInt64Array()
const EMPTY: Array = []


func clear() -> void:
	_buckets.clear()
	_due.clear()
	_steps.clear()


func next_after(step: int) -> int:
	if _steps.is_empty(): return -1
	if _steps[0] > step: return _steps[0]
	var index := _steps.bsearch(step + 1)
	return _steps[index] if index < _steps.size() else -1


func _remove_bucket(step: int) -> void:
	_buckets.erase(step)
	_steps.remove_at(_steps.bsearch(step))


func due_step(actor_id: int) -> int:
	return _due.get(actor_id, -1)


func cancel(actor_id: int) -> void:
	var step := due_step(actor_id)
	if step < 0: return
	var bucket := _buckets[step]
	bucket.erase(actor_id)
	if bucket.is_empty(): _remove_bucket(step)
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
		_steps.insert(_steps.bsearch(due_step), due_step)


func take(step: int) -> Array:
	if not _buckets.has(step):
		return EMPTY
	var bucket: Array = _buckets[step]
	_remove_bucket(step)
	for actor_id: int in bucket: _due.erase(actor_id)
	bucket.sort()
	return bucket
