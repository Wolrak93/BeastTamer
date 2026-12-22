class_name Egg
extends RefCounted
## An egg that waits to hatch (Breeding spec §7). Its child is complete from the start, so loading
## the game again changes nothing.

## The finished beast inside, with id 0 until it hatches. It also holds the ids of the parents.
var child: BeastInstance
## Unix time.
var laid_at := 0


func _init(egg_child: BeastInstance, time: int) -> void:
	child = egg_child
	laid_at = time


## Mother and father.
func get_parent_ids() -> Array[int]:
	return [child.mother_id, child.father_id] as Array[int]


## Seconds until the egg can hatch at the Unix time [param now]; never more than the whole
## incubation, even when the clock was set back.
func remaining_seconds(now: int, config: GeneticsConfig) -> int:
	return clampi(laid_at + config.incubation_seconds - now, 0, config.incubation_seconds)


func is_ready(now: int, config: GeneticsConfig) -> bool:
	return remaining_seconds(now, config) == 0
