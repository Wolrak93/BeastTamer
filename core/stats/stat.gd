class_name Stat
extends RefCounted
## The nine stats of a beast (Combat model v2 spec §3.1).
##
## Stored as int in resources; append new stats at the end only, never reorder,
## otherwise existing data silently changes meaning.

enum Type {
	HP,
	STRENGTH,  ## melee attack
	TOUGHNESS,  ## melee defence
	PRECISION,  ## ranged attack
	AGILITY,  ## ranged defence
	WILLPOWER,  ## mental attack
	RESOLVE,  ## mental defence
	SPEED,  ## move speed and action tempo
	REFLEX,  ## chance to dodge telegraphed attacks
}

const _DISPLAY_NAMES := {
	Type.HP: "HP",
	Type.STRENGTH: "Strength",
	Type.TOUGHNESS: "Toughness",
	Type.PRECISION: "Precision",
	Type.AGILITY: "Agility",
	Type.WILLPOWER: "Willpower",
	Type.RESOLVE: "Resolve",
	Type.SPEED: "Speed",
	Type.REFLEX: "Reflex",
}


## Returns every stat in declaration order.
static func all() -> Array[int]:
	var result: Array[int] = []
	result.assign(Type.values())
	return result


## Human-readable name of a stat, or "" if unknown.
static func display_name(stat: int) -> String:
	return _DISPLAY_NAMES.get(stat, "")
