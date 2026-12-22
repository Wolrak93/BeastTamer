class_name Kinship
extends RefCounted
## Ancestry and kinship of beasts (Breeding spec §3.4). Works on ids only, so released ancestors
## still count. Kinship only triggers a warning; it changes no chance.


## Makes [param mother] and [param father] the parents of [param child] and their parents its
## grandparents.
static func set_parents(
	child: BeastInstance, mother: BeastInstance, father: BeastInstance
) -> void:
	child.mother_id = mother.id
	child.father_id = father.id
	child.grandparent_ids = [
		mother.mother_id, mother.father_id, father.mother_id, father.father_id
	] as Array[int]


## Whether the sets of own id, parents and grandparents of the two beasts overlap: up to aunts,
## uncles and first cousins.
static func are_related(first: BeastInstance, second: BeastInstance) -> bool:
	var known := _family(second)
	return _family(first).any(func(id: int) -> bool: return known.has(id))


## Own id, parents and grandparents without unknown ones (0).
static func _family(beast: BeastInstance) -> Array[int]:
	var ids: Array[int] = [beast.id, beast.mother_id, beast.father_id]
	ids.append_array(beast.grandparent_ids)
	return ids.filter(func(id: int) -> bool: return id != 0)
