class_name Collection
extends RefCounted
## The beasts of one save slot (Individual beasts spec §6.2) and the next free id. Ids only count
## up, also after a release, so references to a beast (e.g. breeding parents) stay unique.

var _beasts: Array[BeastInstance] = []
var _next_id := 1


## [param next_id]: the first id to hand out (a loaded save passes its stored value).
func _init(next_id: int = 1) -> void:
	_next_id = maxi(next_id, 1)


## Adds [param beast] and returns its id. A beast with id 0 gets the next free id; one that
## already has an id (loaded from a save) keeps it, and later ids start above it. Returns 0 and adds
## nothing when the id is already in the collection.
func add(beast: BeastInstance) -> int:
	assert(beast.id >= 0, "Beast ids are never negative")
	if beast.id == 0:
		beast.id = _next_id
	elif find(beast.id) != null:
		return 0
	_next_id = maxi(_next_id, beast.id + 1)
	_beasts.append(beast)
	return beast.id


## Removes the beast with [param beast_id]; false when there is none.
func remove(beast_id: int) -> bool:
	var beast := find(beast_id)
	if beast == null:
		return false
	_beasts.erase(beast)
	return true


## The beast with [param beast_id], or null.
func find(beast_id: int) -> BeastInstance:
	for beast in _beasts:
		if beast.id == beast_id:
			return beast
	return null


## A copy of the list, in the order the beasts were added.
func get_beasts() -> Array[BeastInstance]:
	return _beasts.duplicate()


func size() -> int:
	return _beasts.size()


## The id the next new beast gets (stored in the save).
func get_next_id() -> int:
	return _next_id
