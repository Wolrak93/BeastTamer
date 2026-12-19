class_name AbilityData
extends Resource
## An attack or special ability (design spec §5.3). Pure data; executed by the battle layer.
##
## Damaging abilities (power > 0) carry 1–2 damage types; non-damaging ones (taunt, shield,
## dash, ...) carry none. Rules are enforced by DataValidator.

## How the ability selects what it hits.
enum Shape {
	SINGLE,  ## one target in [member reach] (melee or instant)
	PROJECTILE,  ## travels at [member projectile_speed] up to [member reach]
	CONE,  ## cone of length [member area_size] and width [member cone_angle] towards the target
	CIRCLE,  ## circle of radius [member area_size] around the target point / user
	DASH,  ## user dashes up to [member reach]; damages what it passes through if power > 0
	SELF,  ## affects only the user
}

## Secondary effect applied to whatever the ability hits (or the user for SELF).
## New values are appended at the end: data files store the effect as a number.
enum Effect {
	NONE,
	IMMOBILIZE,  ## target cannot move for the duration
	TAUNT,  ## target must attack the user for the duration
	SHIELD,  ## damage taken reduced by magnitude (0.4 = -40 %)
	BUFF,  ## damage dealt increased by magnitude (0.25 = +25 %)
	HEAL,  ## restores magnitude x max HP at once; weaker with every use (CombatConfig.heal_decay)
	SLOW,  ## move speed reduced by magnitude (0.4 = -40 %) for the duration; dashes unaffected
	## pushes the target magnitude meters away from the hit origin (along the path for
	## projectiles), interrupting its wind-up
	KNOCKBACK,
	WEAKEN,  ## damage taken increased by magnitude (0.25 = +25 %) for the duration
}

## Which attack and defence stats a damaging ability uses (Combat model v2 spec §2, §5.1).
## New values are appended at the end: data files store the category as a number.
enum Category {
	NONE,  ## non-damaging abilities
	MELEE,  ## Strength vs Toughness
	RANGED,  ## Precision vs Agility
	MENTAL,  ## Willpower vs Resolve
}

@export var id: StringName
@export var display_name: String
@export var damage_types: Array[DamageType.Type] = []
## Required for damaging abilities; ignored by non-damaging ones.
@export var category: Category = Category.NONE
@export var power: float = 0.0
## Seconds until the ability can be used again. Cooldowns are the only ability limiter.
@export var cooldown: float = 1.0
## Telegraph time in seconds before the ability resolves (0 = instant).
@export var wind_up: float = 0.0
@export var shape: Shape = Shape.SINGLE
## Reach in meters (targeted shapes, projectile distance, dash length).
@export var reach: float = 2.0
## Cone length or circle radius in meters.
@export var area_size: float = 0.0
## Total cone width in degrees (CONE only).
@export var cone_angle: float = 60.0
@export var projectile_speed: float = 0.0
@export var effect: Effect = Effect.NONE
@export var effect_duration: float = 0.0
@export var effect_magnitude: float = 0.0


func is_damaging() -> bool:
	return power > 0.0


## HEAL and KNOCKBACK act at once; every other effect is a status with a duration.
func has_status_effect() -> bool:
	return effect not in [Effect.NONE, Effect.HEAL, Effect.KNOCKBACK]
