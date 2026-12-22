class_name SaveData
extends RefCounted
## The content of one save slot (Individual beasts spec §6.2): the collection, the last own team and
## the raw entries of beasts that could not be loaded, which are written back unchanged.

## Format version of new saves; SaveSerializer refuses newer ones.
const SCHEMA_VERSION := 2

## Unix time of the new game.
var created_at := 0
## Unix time of the last save.
var played_at := 0
var collection := Collection.new()
## The last own team: beast ids in slot order, 0 = empty slot.
var team: Array[int] = []
## Raw entries of beasts that could not be loaded (unknown species, bad or taken id).
var unloaded_beasts: Array[Dictionary] = []
## Loaded from an older schema version and not written since. Not saved; GameSession writes such a
## save once after opening it, so its randomly drawn values are drawn only once.
var migrated := false


## The highest level in the collection; 0 when it is empty.
func get_highest_level() -> int:
	var highest := 0
	for beast in collection.get_beasts():
		highest = maxi(highest, beast.level)
	return highest


## Whether the beast with [param beast_id] is in the own team; never for 0 (an empty slot).
func is_in_team(beast_id: int) -> bool:
	return beast_id != 0 and team.has(beast_id)


## Releases the beast with [param beast_id] (spec §8.4): false for a team member or an unknown id.
## Ids are never handed out again.
func release(beast_id: int) -> bool:
	if is_in_team(beast_id):
		return false
	return collection.remove(beast_id)
