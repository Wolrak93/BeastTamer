class_name StanceData
extends Resource
## A tactical stance (design spec §3.1). Shapes the autonomous behaviour of a beast:
## how it positions itself, how often it attacks and how willing it is to dodge.
## Defaults equal the Balanced stance. Live values: data/stances/*.tres.

enum MovementMode {
	ATTACK_RANGE,  ## approach until the basic attack reaches, then hold
	CLOSE_IN,  ## get into melee distance regardless of reach
	KEEP_AWAY,  ## keep at least keep_away_distance between itself and its target
	GUARD,  ## stay within guard_radius of an ally and fight whoever attacks it
}

@export var id: StringName = &"balanced"
@export var display_name: String = "Balanced"
@export var movement_mode: MovementMode = MovementMode.ATTACK_RANGE
## > 1 attacks more often (shorter basic attack cooldown), < 1 less often.
@export var attack_rate_multiplier: float = 1.0
@export var damage_dealt_multiplier: float = 1.0
@export var damage_taken_multiplier: float = 1.0
## Multiplies the Reflex-based chance of dodging a telegraphed attack (Combat model v2 spec §3.5).
@export var dodge_chance_multiplier: float = 1.0
## KEEP_AWAY: minimum distance to the target in meters.
@export var keep_away_distance: float = 6.0
## GUARD: maximum distance to the protected ally in meters.
@export var guard_radius: float = 4.0
