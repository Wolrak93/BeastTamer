class_name DamageType
extends RefCounted
## Damage types carried by attacks — never by beasts (design spec §2.1, Combat model v2 spec §6.1).
##
## Stored as int in resources; append new types at the end only, never reorder,
## otherwise existing .tres data silently changes meaning.

enum Type {
	SLASHING,
	PIERCING,
	BLUDGEONING,
	FIRE,
	COLD,
	LIGHTNING,
	ACID,
	POISON,
	SONIC,
	NECROTIC,
	RADIANT,
	PSYCHIC,
	WATER,
}

const _DISPLAY_NAMES := {
	Type.SLASHING: "Slashing",
	Type.PIERCING: "Piercing",
	Type.BLUDGEONING: "Bludgeoning",
	Type.FIRE: "Fire",
	Type.COLD: "Cold",
	Type.LIGHTNING: "Lightning",
	Type.ACID: "Acid",
	Type.POISON: "Poison",
	Type.SONIC: "Sonic",
	Type.NECROTIC: "Necrotic",
	Type.RADIANT: "Radiant",
	Type.PSYCHIC: "Psychic",
	Type.WATER: "Water",
}


## Returns every damage type in declaration order.
static func all() -> Array[int]:
	var result: Array[int] = []
	result.assign(Type.values())
	return result


## Human-readable name of a damage type, or "" if unknown.
static func display_name(type: int) -> String:
	return _DISPLAY_NAMES.get(type, "")
