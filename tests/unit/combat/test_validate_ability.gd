extends GutTest
## Tests for DataValidator.validate_ability (design spec §5.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const Shape = AbilityData.Shape
const Effect = AbilityData.Effect


func _assert_error(errors: Array[String], fragment: String) -> void:
	var found := errors.any(func(e: String) -> bool: return e.containsn(fragment))
	assert_true(found, "expected an error containing '%s', got %s" % [fragment, errors])


func test_valid_ability_passes() -> void:
	assert_eq(DataValidator.validate_ability(Fx.ability()), [] as Array[String])


func test_ability_needs_id() -> void:
	_assert_error(DataValidator.validate_ability(Fx.ability(&"")), "id")


func test_damaging_ability_needs_a_damage_type() -> void:
	_assert_error(DataValidator.validate_ability(Fx.ability(&"a", [], 10.0)), "damage type")


func test_ability_has_at_most_two_damage_types() -> void:
	var a := Fx.ability(&"a", [D.FIRE, D.COLD, D.ACID])
	_assert_error(DataValidator.validate_ability(a), "damage type")


func test_ability_damage_types_are_distinct() -> void:
	_assert_error(DataValidator.validate_ability(Fx.ability(&"a", [D.FIRE, D.FIRE])), "duplicate")


func test_non_damaging_ability_has_no_damage_types() -> void:
	var a := Fx.ability(&"taunt", [D.FIRE], 0.0)
	a.effect = Effect.TAUNT
	a.effect_duration = 2.0
	_assert_error(DataValidator.validate_ability(a), "damage type")


func test_non_damaging_ability_without_damage_types_passes() -> void:
	var a := Fx.ability(&"taunt", [], 0.0)
	a.effect = Effect.TAUNT
	a.effect_duration = 2.0
	assert_eq(DataValidator.validate_ability(a), [] as Array[String])


func test_ability_power_not_negative() -> void:
	_assert_error(DataValidator.validate_ability(Fx.ability(&"a", [D.FIRE], -1.0)), "power")


func test_ability_cooldown_positive() -> void:
	_assert_error(DataValidator.validate_ability(Fx.ability(&"a", [D.FIRE], 10.0, 0.0)), "cooldown")


func test_ability_wind_up_not_negative() -> void:
	var a := Fx.ability()
	a.wind_up = -0.5
	_assert_error(DataValidator.validate_ability(a), "wind_up")


func test_area_shapes_need_area_size() -> void:
	for shape in [Shape.CONE, Shape.CIRCLE]:
		var a := Fx.ability()
		a.shape = shape
		a.area_size = 0.0
		_assert_error(DataValidator.validate_ability(a), "area_size")


func test_projectile_needs_speed() -> void:
	var a := Fx.ability()
	a.shape = Shape.PROJECTILE
	a.projectile_speed = 0.0
	_assert_error(DataValidator.validate_ability(a), "projectile_speed")


func test_targeted_shapes_need_reach() -> void:
	var a := Fx.ability()
	a.reach = 0.0
	_assert_error(DataValidator.validate_ability(a), "reach")


func test_effect_needs_duration() -> void:
	var a := Fx.ability()
	a.effect = Effect.IMMOBILIZE
	a.effect_duration = 0.0
	_assert_error(DataValidator.validate_ability(a), "effect_duration")


func test_cone_needs_valid_angle() -> void:
	var cone := Fx.ability()
	cone.shape = Shape.CONE
	cone.area_size = 5.0
	cone.cone_angle = 0.0
	_assert_error(DataValidator.validate_ability(cone), "cone_angle")
	cone.cone_angle = 400.0
	_assert_error(DataValidator.validate_ability(cone), "cone_angle")


func test_cone_with_valid_angle_passes() -> void:
	var cone := Fx.ability()
	cone.shape = Shape.CONE
	cone.area_size = 5.0
	cone.cone_angle = 60.0
	assert_eq(DataValidator.validate_ability(cone), [] as Array[String])
