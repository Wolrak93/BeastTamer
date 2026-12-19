class_name AbilityRules
extends RefCounted
## Rules for special abilities (design spec §3.3/§3.4): targeting, reach, area hits,
## hit resolution, effects, heals (with decay) and knockback (Cycle 2 spec §5).
## Timing, projectiles and visuals live in the battle layer.
##
## Shapes:
## - SINGLE / PROJECTILE / DASH: aimed at a target within [member AbilityData.reach].
## - CONE: from the caster towards the target, [member AbilityData.area_size] long.
## - CIRCLE: radius [member AbilityData.area_size] around the target (reach > 0)
##   or around the caster (reach 0, no target needed).
## - SELF: affects only the caster.

const Shape = AbilityData.Shape
const Effect = AbilityData.Effect

## Pushes (knockback, dashes) stop this many meters inside the arena edge.
const ARENA_MARGIN := 1.0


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


## Starts the cooldown of [param ability], scaled by the caster's Speed (cooldown factor).
static func start_cooldown(caster: BeastState, ability: AbilityData) -> void:
	caster.cooldowns.start(ability.id, ability.cooldown * caster.stats.cooldown_factor)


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


## HP one HEAL cast restores to [param target]: magnitude x the target's max HP, times
## [param heal_decay] for every heal the caster cast before (rounded; 0 once it faded out).
static func heal_amount(
	ability: AbilityData, caster: BeastState, target: BeastState, heal_decay: float
) -> int:
	var share := ability.effect_magnitude * pow(heal_decay, caster.heals_cast)
	return roundi(share * target.max_hp)


## Resolves one HEAL cast on [param targets] and counts it as one heal of the caster, however
## many beasts it reaches. Returns the HP restored per target, in the same order.
static func resolve_heal(
	ability: AbilityData, caster: BeastState, targets: Array[BeastState], heal_decay: float
) -> Array[int]:
	var restored: Array[int] = []
	for target in targets:
		restored.append(target.heal(heal_amount(ability, caster, target, heal_decay)))
	caster.heals_cast += 1
	return restored


## Where a KNOCKBACK pushes a target at [param target_pos]: [param distance] meters straight
## away from the point [param from] on the ground plane, kept inside the arena.
static func knockback_point(
	from: Vector3, target_pos: Vector3, distance: float, arena_half_size: float
) -> Vector3:
	var away := Vector3(target_pos.x - from.x, 0.0, target_pos.z - from.z)
	if away.length_squared() < 0.0001:
		# Same spot: push towards the arena centre (or back if already there).
		away = Vector3(-target_pos.x, 0.0, -target_pos.z)
		if away.length_squared() < 0.0001:
			away = Vector3.BACK
	var point := target_pos + away.normalized() * distance
	var limit := arena_half_size - ARENA_MARGIN
	point.x = clampf(point.x, -limit, limit)
	point.z = clampf(point.z, -limit, limit)
	return point
