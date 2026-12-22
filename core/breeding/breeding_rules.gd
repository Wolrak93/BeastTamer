class_name BreedingRules
extends RefCounted
## Who can breed with whom, and who is the mother (Breeding spec §3.3).

## Why a pair cannot breed, in the order of the checks; NONE = the pair is valid.
enum Problem { NONE, SAME_BEAST, BOUND, NO_COMMON_GROUP, SAME_SEX }

const _REASONS := {
	Problem.SAME_BEAST: "Same beast",
	Problem.BOUND: "Has an egg",
	Problem.NO_COMMON_GROUP: "No shared group",
	Problem.SAME_SEX: "Same sex",
}


## The first problem of the pair. [param bound_ids]: the parents of eggs that have not hatched.
static func check(
	first: BeastInstance, second: BeastInstance, bound_ids: Array[int] = []
) -> Problem:
	if first == second:
		return Problem.SAME_BEAST
	if bound_ids.has(first.id) or bound_ids.has(second.id):
		return Problem.BOUND
	if not can_mix(first.species, second.species):
		return Problem.NO_COMMON_GROUP
	if first.sex == second.sex and first.sex != Sex.Type.NONE:
		return Problem.SAME_SEX
	return Problem.NONE


## The mother of a valid pair: the female, or the genderless beast next to a male. When both are
## genderless it is [param first].
static func mother_of(first: BeastInstance, second: BeastInstance) -> BeastInstance:
	if second.sex == Sex.Type.FEMALE or first.sex == Sex.Type.MALE:
		return second
	return first


## Whether the two species are the same or share a breeding group (spec §3.1).
static func can_mix(first: BeastSpeciesData, second: BeastSpeciesData) -> bool:
	if first.id == second.id:
		return true
	for type in first.creature_types:
		for other in second.creature_types:
			if type.breeding_group == other.breeding_group:
				return true
	return false


## A short reason for the player; "" for NONE.
static func describe(problem: Problem) -> String:
	return _REASONS.get(problem, "")
