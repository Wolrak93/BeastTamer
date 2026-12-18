class_name AbilityRules
extends RefCounted
## Rules for special abilities (design spec §3.3/§3.4): targeting, reach, area hits,
## hit resolution and effects. Timing, projectiles and visuals live in the battle layer.
##
## Shapes:
## - SINGLE / PROJECTILE / DASH: aimed at a target within [member AbilityData.reach].
## - CONE: from the caster towards the target, [member AbilityData.area_size] long.
## - CIRCLE: radius [member AbilityData.area_size] around the target (reach > 0)
##   or around the caster (reach 0, no target needed).
## - SELF: affects only the caster.

const Shape = AbilityData.Shape
const Effect = AbilityData.Effect


static func needs_target(ability: AbilityData) -> bool:
	match ability.shape:
		Shape.SELF:
			return false
		Shape.CIRCLE:
			return ability.reach > 0.0
	return true


## Whether a target [param distance] meters away can be aimed at.
static func is_in_reach(ability: AbilityData, distance: float) -> bool:
	if not needs_target(ability):
		return true
	if ability.shape == Shape.CONE:
		return distance <= ability.area_size
	return distance <= ability.reach


static func can_cast(caster: BeastState, ability: AbilityData) -> bool:
	return caster.is_alive() and caster.cooldowns.is_ready(ability.id)


static func start_cooldown(caster: BeastState, ability: AbilityData) -> void:
	caster.cooldowns.start(ability.id, ability.cooldown)


## Center of a CIRCLE: the aimed point, or the caster for self-centered circles.
static func area_center(ability: AbilityData, caster_pos: Vector3, aim_point: Vector3) -> Vector3:
	return aim_point if ability.reach > 0.0 else caster_pos


## Whether [param point] lies in the CIRCLE / CONE area of [param ability] cast from
## [param caster_pos] at [param aim_point]. Other shapes have no area.
static func is_hit_by_area(
	ability: AbilityData, caster_pos: Vector3, aim_point: Vector3, point: Vector3
) -> bool:
	match ability.shape:
		Shape.CIRCLE:
			var center := area_center(ability, caster_pos, aim_point)
			return AreaGeometry.in_circle(center, ability.area_size, point)
		Shape.CONE:
			return AreaGeometry.in_cone(
				caster_pos, aim_point - caster_pos, ability.area_size, ability.cone_angle, point
			)
	return false


## Applies one hit of [param ability] to [param target]: damage, then the effect.
## An evading (invulnerable) target takes neither.
static func resolve_hit(
	ability: AbilityData, caster: BeastState, target: BeastState, calculator: DamageCalculator
) -> DamageCalculator.Result:
	var result := calculator.calculate(ability, caster, target)
	if result.evaded:
		return result
	target.apply_damage(result.amount)
	target.add_status(ability.effect, ability.effect_duration, ability.effect_magnitude, caster)
	return result


## Applies a SELF ability's effect to its caster.
static func apply_to_self(ability: AbilityData, caster: BeastState) -> void:
	caster.add_status(ability.effect, ability.effect_duration, ability.effect_magnitude, caster)
