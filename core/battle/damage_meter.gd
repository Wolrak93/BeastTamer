class_name DamageMeter
extends RefCounted
## Damage dealt to training dummies (Cycle 2 spec §7): the total and the damage per second
## over the last [constant WINDOW] seconds. Times are battle seconds.

## Seconds the DPS looks back (a display setting, not balancing).
const WINDOW := 5.0

var _total := 0
var _hits: Array[Vector2] = []  # x = time, y = amount


## Records [param amount] damage dealt at battle time [param time].
func record(time: float, amount: int) -> void:
	_total += amount
	_hits.append(Vector2(time, amount))


func get_total() -> int:
	return _total


## Damage of the last WINDOW seconds before [param now], per second.
func get_dps(now: float) -> float:
	while not _hits.is_empty() and _hits[0].x <= now - WINDOW:
		_hits.pop_front()
	var recent := 0.0
	for hit in _hits:
		recent += hit.y
	return recent / WINDOW


func reset() -> void:
	_total = 0
	_hits.clear()
