class_name CollectionSort
extends RefCounted
## The orders of the collection screen's list (Individual beasts spec §8.4).

enum Order { LEVEL, SPECIES }


## A sorted copy of [param beasts]:
## LEVEL: highest level first, then species display name, then id.
## SPECIES: species display name, then highest level first, then id.
static func sorted(beasts: Array[BeastInstance], order: Order) -> Array[BeastInstance]:
	var result := beasts.duplicate()
	if order == Order.LEVEL:
		result.sort_custom(_before_by_level)
	else:
		result.sort_custom(_before_by_species)
	return result


static func _before_by_level(a: BeastInstance, b: BeastInstance) -> bool:
	if a.level != b.level:
		return a.level > b.level
	return _before_by_species_then_id(a, b)


static func _before_by_species(a: BeastInstance, b: BeastInstance) -> bool:
	if a.species.display_name != b.species.display_name:
		return a.species.display_name < b.species.display_name
	if a.level != b.level:
		return a.level > b.level
	return a.id < b.id


static func _before_by_species_then_id(a: BeastInstance, b: BeastInstance) -> bool:
	if a.species.display_name != b.species.display_name:
		return a.species.display_name < b.species.display_name
	return a.id < b.id
