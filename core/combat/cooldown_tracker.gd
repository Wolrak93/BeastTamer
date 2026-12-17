class_name CooldownTracker
extends RefCounted
## Tracks remaining cooldown time per key (ability id, "dodge", ...).

var _remaining: Dictionary = {}  # StringName -> float seconds


func start(key: StringName, duration: float) -> void:
	if duration <= 0.0:
		_remaining.erase(key)
	else:
		_remaining[key] = duration


func tick(delta: float) -> void:
	for key in _remaining.keys():
		var left: float = _remaining[key] - delta
		if left <= 0.0:
			_remaining.erase(key)
		else:
			_remaining[key] = left


func is_ready(key: StringName) -> bool:
	return not _remaining.has(key)


func remaining(key: StringName) -> float:
	return _remaining.get(key, 0.0)


func reset_all() -> void:
	_remaining.clear()
