class_name SaveData
extends RefCounted
## The content of one save slot (Individual beasts spec §6.2): the collection, the last own team and
## the raw entries of beasts that could not be loaded, which are written back unchanged.

## Format version of new saves; SaveSerializer refuses newer ones.
const SCHEMA_VERSION := 1

## Unix time of the new game.
var created_at := 0
## Unix time of the last save.
var played_at := 0
var collection := Collection.new()
## The last own team: beast ids in slot order, 0 = empty slot.
var team: Array[int] = []
## Raw entries of beasts that could not be loaded (unknown species, bad or taken id).
var unloaded_beasts: Array[Dictionary] = []


## The highest level in the collection; 0 when it is empty.
func get_highest_level() -> int:
	var highest := 0
	for beast in collection.get_beasts():
		highest = maxi(highest, beast.level)
	return highest
