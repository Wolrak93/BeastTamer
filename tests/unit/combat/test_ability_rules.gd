extends GutTest
## Tests for AbilityRules: targeting, reach, area hits, hit resolution and effects.

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const Shape = AbilityData.Shape
const Effect = AbilityData.Effect

var _calc: DamageCalculator


func before_each() -> void:
	_calc = DamageCalculator.new(TypeChart.new(TypeConfig.new()))


func _ability(shape: Shape, reach: float = 2.0, area: float = 0.0) -> AbilityData:
	var a := Fx.ability(&"special", [D.FIRE], 10.0, 5.0)
	a.shape = shape
	a.reach = reach
	a.area_size = area
	return a


func test_targeted_shapes_need_a_target() -> void:
	assert_true(AbilityRules.needs_target(_ability(Shape.SINGLE)))
	assert_true(AbilityRules.needs_target(_ability(Shape.PROJECTILE, 8.0)))
	assert_true(AbilityRules.needs_target(_ability(Shape.CONE, 0.0, 5.0)))
	assert_true(AbilityRules.needs_target(_ability(Shape.DASH, 8.0)))
	assert_true(AbilityRules.needs_target(_ability(Shape.CIRCLE, 8.0, 2.0)), "circle at target")


func test_self_and_self_centered_circle_need_no_target() -> void:
	assert_false(AbilityRules.needs_target(_ability(Shape.SELF, 0.0)))
	assert_false(AbilityRules.needs_target(_ability(Shape.CIRCLE, 0.0, 4.0)))


func test_reach_check() -> void:
	assert_true(AbilityRules.is_in_reach(_ability(Shape.SINGLE, 2.0), 1.9))
	assert_false(AbilityRules.is_in_reach(_ability(Shape.SINGLE, 2.0), 2.1))
	assert_true(AbilityRules.is_in_reach(_ability(Shape.SELF, 0.0), 50.0), "no target, no reach")


func test_cone_reach_is_its_length() -> void:
	assert_true(AbilityRules.is_in_reach(_ability(Shape.CONE, 0.0, 5.0), 4.5))
	assert_false(AbilityRules.is_in_reach(_ability(Shape.CONE, 0.0, 5.0), 5.5))


func test_can_cast_needs_living_caster_and_ready_cooldown() -> void:
	var caster := Fx.beast()
	var ability := _ability(Shape.SINGLE)
	assert_true(AbilityRules.can_cast(caster, ability))
	AbilityRules.start_cooldown(caster, ability)
	assert_false(AbilityRules.can_cast(caster, ability))
	assert_almost_eq(caster.cooldowns.remaining(ability.id), 5.0, 0.001)


func test_dead_caster_cannot_cast() -> void:
	var caster := Fx.beast()
	caster.apply_damage(9999)
	assert_false(AbilityRules.can_cast(caster, _ability(Shape.SELF, 0.0)))


func test_circle_centers_on_target_or_caster() -> void:
	var caster_pos := Vector3(0, 0, 0)
	var target_pos := Vector3(6, 0, 0)
	assert_eq(
		AbilityRules.area_center(_ability(Shape.CIRCLE, 8.0, 2.0), caster_pos, target_pos),
		target_pos
	)
	assert_eq(
		AbilityRules.area_center(_ability(Shape.CIRCLE, 0.0, 4.0), caster_pos, target_pos),
		caster_pos
	)


func test_area_hit_for_circle() -> void:
	var quake := _ability(Shape.CIRCLE, 0.0, 4.0)
	assert_true(
		AbilityRules.is_hit_by_area(quake, Vector3.ZERO, Vector3(9, 0, 0), Vector3(3, 0, 0))
	)
	assert_false(
		AbilityRules.is_hit_by_area(quake, Vector3.ZERO, Vector3(9, 0, 0), Vector3(5, 0, 0))
	)


func test_area_hit_for_cone_points_at_aim() -> void:
	var breath := _ability(Shape.CONE, 0.0, 5.0)
	var aim := Vector3(5, 0, 0)
	assert_true(AbilityRules.is_hit_by_area(breath, Vector3.ZERO, aim, Vector3(3, 0, 0.5)))
	assert_false(AbilityRules.is_hit_by_area(breath, Vector3.ZERO, aim, Vector3(-3, 0, 0)))


func test_resolve_hit_deals_damage() -> void:
	var caster := Fx.beast()
	var target := Fx.beast(null, 1)
	var result := AbilityRules.resolve_hit(_ability(Shape.SINGLE), caster, target, _calc)
	assert_eq(result.amount, 10)
	assert_eq(target.hp, target.max_hp - 10)


func test_resolve_hit_applies_effect_to_target() -> void:
	var caster := Fx.beast()
	var target := Fx.beast(null, 1)
	var grip := _ability(Shape.SINGLE, 7.0)
	grip.effect = Effect.IMMOBILIZE
	grip.effect_duration = 2.0
	AbilityRules.resolve_hit(grip, caster, target, _calc)
	assert_true(target.is_immobilized())


func test_taunt_makes_caster_the_taunt_source() -> void:
	var caster := Fx.beast()
	var target := Fx.beast(null, 1)
	var taunt := Fx.ability(&"taunt", [], 0.0, 10.0)
	taunt.shape = Shape.CIRCLE
	taunt.reach = 0.0
	taunt.area_size = 6.0
	taunt.effect = Effect.TAUNT
	taunt.effect_duration = 4.0
	var result := AbilityRules.resolve_hit(taunt, caster, target, _calc)
	assert_eq(result.amount, 0)
	assert_eq(target.get_taunt_source(), caster)


func test_evaded_hit_has_no_damage_and_no_effect() -> void:
	var caster := Fx.beast()
	var target := Fx.beast(null, 1)
	target.make_invulnerable(0.5)
	var grip := _ability(Shape.SINGLE)
	grip.effect = Effect.IMMOBILIZE
	grip.effect_duration = 2.0
	var result := AbilityRules.resolve_hit(grip, caster, target, _calc)
	assert_true(result.evaded)
	assert_eq(target.hp, target.max_hp)
	assert_false(target.is_immobilized())


func test_apply_to_self_shields_caster() -> void:
	var caster := Fx.beast()
	var guard := Fx.ability(&"guard", [], 0.0, 10.0)
	guard.shape = Shape.SELF
	guard.reach = 0.0
	guard.effect = Effect.SHIELD
	guard.effect_duration = 4.0
	guard.effect_magnitude = 0.5
	AbilityRules.apply_to_self(guard, caster)
	assert_true(caster.has_status(Effect.SHIELD))
	assert_almost_eq(caster.get_damage_taken_multiplier(), 0.5, 0.001)


func test_cooldown_scales_with_the_casters_cooldown_factor() -> void:
	var caster := Fx.beast(Fx.species(), 0, Fx.stats_with_cooldown_factor(1.2))
	var ability := _ability(Shape.SINGLE)
	AbilityRules.start_cooldown(caster, ability)
	assert_almost_eq(caster.cooldowns.remaining(ability.id), 6.0, 0.001)
