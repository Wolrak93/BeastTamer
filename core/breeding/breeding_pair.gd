class_name BreedingPair
extends RefCounted
## The beasts picked on the breeding screen (Breeding spec §3.3, §9.1): who can still be picked,
## who becomes the mother and whether the two are related.

## The beast picked first; null = none.
var first: BeastInstance
## Only set while [member first] is.
var second: BeastInstance


## Picks [param beast], or drops it when it is picked already. With two beasts picked, a third one
## replaces the second.
func toggle(beast: BeastInstance) -> void:
	if beast == first:
		first = second
		second = null
	elif beast == second:
		second = null
	elif first == null:
		first = beast
	else:
		second = beast


func clear() -> void:
	first = null
	second = null


func is_complete() -> bool:
	return first != null and second != null


## The ids of the picked beasts.
func get_ids() -> Array[int]:
	var ids: Array[int] = []
	for beast: BeastInstance in [first, second]:
		if beast != null:
			ids.append(beast.id)
	return ids


## Why [param beast] cannot be picked: it is bound or does not fit the first beast. NONE for a
## picked beast, so it can be dropped. [param bound_ids]: see SaveData.get_bound_ids.
func problem_of(beast: BeastInstance, bound_ids: Array[int]) -> BreedingRules.Problem:
	if beast == first or beast == second:
		return BreedingRules.Problem.NONE
	if first != null:
		return BreedingRules.check(first, beast, bound_ids)
	if bound_ids.has(beast.id):
		return BreedingRules.Problem.BOUND
	return BreedingRules.Problem.NONE


## Null while the pair is not complete.
func get_mother() -> BeastInstance:
	return BreedingRules.mother_of(first, second) if is_complete() else null


## Null while the pair is not complete.
func get_father() -> BeastInstance:
	if not is_complete():
		return null
	return second if get_mother() == first else first


## Whether the player can choose the mother: both beasts are genderless.
func can_swap() -> bool:
	return is_complete() and first.sex == Sex.Type.NONE and second.sex == Sex.Type.NONE


func swap() -> void:
	var old_first := first
	first = second
	second = old_first


func is_related() -> bool:
	return is_complete() and Kinship.are_related(first, second)
