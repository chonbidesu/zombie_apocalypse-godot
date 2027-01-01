extends RefCounted
## PdsMetrics. One writer per collector. Merge only after ownership returns.
## Scope keys are captured on entry so changes of form or step do not split a call.
var enabled: bool
var counts := {}
var exclusive_usec := {}
var threads := {}
var errors: Array[String] = []
var _stack: Array[Dictionary] = []


func _init(active: bool = true) -> void:
	enabled = active


func _key(cause: String, step: int, owner: String, faction: String) -> String:
	var tid := OS.get_thread_caller_id()
	var role := "main" if tid == OS.get_main_thread_id() else "worker"
	threads[tid] = role
	return "%s/%s/%s/%d/%s" % [cause, owner, faction, step, role]


func count(cause: String, amount: int = 1, step: int = -1, owner: String = "world",
		faction: String = "-") -> void:
	if not enabled: return
	var key := _key(cause, step, owner, faction)
	counts[key] = counts.get(key, 0) + amount


func begin_scope(cause: String, step: int = -1, owner: String = "world", faction: String = "-") -> void:
	if not enabled: return
	var key := _key(cause, step, owner, faction)
	counts[key] = counts.get(key, 0) + 1
	_stack.append({"name": cause, "key": key, "start": Time.get_ticks_usec(), "child": 0})


func end_scope(cause: String) -> void:
	if not enabled: return
	var now := Time.get_ticks_usec()
	if _stack.is_empty() or _stack.back().name != cause:
		errors.append("Unmatched scope " + cause)
		return
	var scope: Dictionary = _stack.pop_back()
	var elapsed: int = now - scope.start
	exclusive_usec[scope.key] = exclusive_usec.get(scope.key, 0) + elapsed - scope.child
	if not _stack.is_empty(): _stack.back().child += elapsed


func merge(other: RefCounted) -> void:
	if not enabled: return
	if other == self or not other._stack.is_empty() or not _stack.is_empty():
		errors.append("Cannot merge an active or identical collector")
		return
	for key in other.counts: counts[key] = counts.get(key, 0) + other.counts[key]
	for key in other.exclusive_usec:
		exclusive_usec[key] = exclusive_usec.get(key, 0) + other.exclusive_usec[key]
	threads.merge(other.threads)
	errors.append_array(other.errors)


func complete() -> bool:
	return _stack.is_empty() and errors.is_empty()


func report() -> Dictionary:
	return {"counts": counts, "exclusive_usec": exclusive_usec, "threads": threads,
		"errors": errors, "open_scopes": _stack.size(), "allocations": "unavailable"}
