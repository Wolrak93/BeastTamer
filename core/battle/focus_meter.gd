class_name FocusMeter
extends RefCounted
## Per-battle slow-motion budget (design spec §4.1). Measured in real (unscaled) seconds:
## drains while active, recharges slowly while inactive, switches off when empty.
## Starting needs a small minimum so it cannot flicker on and off at the very end.

signal active_changed(active: bool)

## Remaining real seconds of slow motion.
var value: float

var _config: CombatConfig
var _active := false


func _init(config: CombatConfig) -> void:
	_config = config
	value = config.focus_capacity


func is_active() -> bool:
	return _active


func get_fraction() -> float:
	return value / _config.focus_capacity


func can_start() -> bool:
	return value >= _config.focus_min_to_start


## Switches slow motion on (if enough is left) or off. Returns the new state.
func toggle() -> bool:
	if _active:
		_set_active(false)
	elif can_start():
		_set_active(true)
	return _active


## Advances by [param real_delta] unscaled seconds.
func tick(real_delta: float) -> void:
	if _active:
		value = maxf(value - real_delta, 0.0)
		if value <= 0.0:
			_set_active(false)
	else:
		value = minf(value + real_delta * _config.focus_recharge_rate, _config.focus_capacity)


## Engine time scale this meter asks for.
func get_time_scale() -> float:
	return _config.focus_time_scale if _active else 1.0


func _set_active(active: bool) -> void:
	if active == _active:
		return
	_active = active
	active_changed.emit(active)
