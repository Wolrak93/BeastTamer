class_name DamageMeter
extends RefCounted
## Damage dealt to training dummies (Cycle 2 spec §7): the total and the damage per second
## over the last [constant WINDOW] seconds. Times are battle seconds.

## Seconds the DPS looks back (a display setting, not balancing).
const WINDOW := 5.0

var _total := 0
## Recent hits, oldest first: battle times (float64) and amounts, index by index.
var _times := PackedFloat64Array()
var _amounts := PackedInt32Array()


## Records [param amount] damage dealt at battle time [param time]. Hits older than the
## window are dropped here too, so the list stays short when nobody asks for the DPS.
func record(time: float, amount: int) -> void:
	_total += amount
	_times.append(time)
	_amounts.append(amount)
	_prune(time)


func get_total() -> int:
	return _total


## Damage of the last WINDOW seconds before [param now], per second. The window is
## (now - WINDOW, now].
func get_dps(now: float) -> float:
	_prune(now)
	var recent := 0
	for amount in _amounts:
		recent += amount
	return recent / WINDOW


func reset() -> void:
	_total = 0
	_times.clear()
	_amounts.clear()


## Drops the hits at or before [param now] - WINDOW.
func _prune(now: float) -> void:
	var old := 0
	while old < _times.size() and _times[old] <= now - WINDOW:
		old += 1
	if old > 0:
		_times = _times.slice(old)
		_amounts = _amounts.slice(old)
