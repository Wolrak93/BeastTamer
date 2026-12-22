class_name Sex
extends RefCounted
## The sex of a beast (Breeding spec §3.2): female or male with equal chance, NONE exactly for
## genderless species.

enum Type { FEMALE, MALE, NONE }

## [method from_id] result for anything that is not a stored id.
const UNKNOWN := -1
## Persisted in save files: never change an id.
const _IDS := {Type.FEMALE: "female", Type.MALE: "male", Type.NONE: "none"}
const _NAMES := {Type.FEMALE: "Female", Type.MALE: "Male", Type.NONE: "Genderless"}


static func random(species: BeastSpeciesData, rng: RandomNumberGenerator) -> int:
	if species.genderless:
		return Type.NONE
	return Type.FEMALE if rng.randf() < 0.5 else Type.MALE


## Whether a beast of [param species] can have [param sex]; false for UNKNOWN.
static func matches(sex: int, species: BeastSpeciesData) -> bool:
	if species.genderless:
		return sex == Type.NONE
	return sex == Type.FEMALE or sex == Type.MALE


static func to_id(sex: int) -> String:
	return _IDS[sex]


## The sex stored as [param id], or [constant UNKNOWN].
static func from_id(id: Variant) -> int:
	if id is String:
		for sex: int in _IDS:
			if _IDS[sex] == id:
				return sex
	return UNKNOWN


static func display_name(sex: int) -> String:
	return _NAMES[sex]
