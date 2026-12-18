extends GutTest
## Tests for DataValidator rules of the Cycle 2 effects (spec §5): heal, slow, knockback, weaken.

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const Shape = AbilityData.Shape
const Effect = AbilityData.Effect


func _assert_error(errors: Array[String], fragment: String) -> void:
	var found := errors.any(func(e: String) -> bool: return e.containsn(fragment))
	assert_true(found, "expected an error containing '%s', got %s" % [fragment, errors])


func _heal(shape: Shape = Shape.SELF, magnitude: float = 0.25) -> AbilityData:
	var a := Fx.ability(&"mend", [], 0.0, 10.0)
	a.shape = shape
	a.reach = 0.0
	a.area_size = 5.0
	a.effect = Effect.HEAL
	a.effect_magnitude = magnitude
	return a


func _with_effect(effect: Effect, magnitude: float, duration: float = 0.0) -> AbilityData:
	var a := Fx.ability(&"special", [D.COLD], 10.0, 5.0)
	a.effect = effect
	a.effect_magnitude = magnitude
	a.effect_duration = duration
	return a


func test_self_heal_needs_no_duration() -> void:
	assert_eq(DataValidator.validate_ability(_heal()), [] as Array[String])


func test_area_heal_around_the_caster_is_valid() -> void:
	assert_eq(DataValidator.validate_ability(_heal(Shape.CIRCLE)), [] as Array[String])


func test_heal_magnitude_is_a_fraction_of_max_hp() -> void:
	_assert_error(DataValidator.validate_ability(_heal(Shape.SELF, 0.0)), "heal magnitude")
	_assert_error(DataValidator.validate_ability(_heal(Shape.SELF, 1.5)), "heal magnitude")


func test_heal_deals_no_damage() -> void:
	var a := _heal()
	a.power = 5.0
	a.damage_types.assign([D.RADIANT])
	_assert_error(DataValidator.validate_ability(a), "heal deals no damage")


func test_heal_is_self_or_a_circle_around_the_caster() -> void:
	var targeted := _heal(Shape.CIRCLE)
	targeted.reach = 6.0
	_assert_error(DataValidator.validate_ability(targeted), "around the caster")
	var single := _heal(Shape.SINGLE)
	single.reach = 2.0
	_assert_error(DataValidator.validate_ability(single), "around the caster")


func test_knockback_needs_no_duration() -> void:
	assert_eq(
		DataValidator.validate_ability(_with_effect(Effect.KNOCKBACK, 3.0)), [] as Array[String]
	)


func test_knockback_distance_must_be_positive() -> void:
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.KNOCKBACK, 0.0)), "knockback")


func test_knockback_needs_a_target() -> void:
	var a := _with_effect(Effect.KNOCKBACK, 3.0)
	a.shape = Shape.SELF
	_assert_error(DataValidator.validate_ability(a), "knockback needs a target")


func test_effects_keep_their_stored_numbers() -> void:
	# Data files store the effect as a number: these must never change.
	assert_eq(Effect.IMMOBILIZE as int, 1)
	assert_eq(Effect.TAUNT as int, 2)
	assert_eq(Effect.SHIELD as int, 3)
	assert_eq(Effect.BUFF as int, 4)
	assert_eq(Effect.HEAL as int, 5)
	assert_eq(Effect.SLOW as int, 6)
	assert_eq(Effect.KNOCKBACK as int, 7)
	assert_eq(Effect.WEAKEN as int, 8)


func test_slow_and_weaken_are_statuses_with_a_duration() -> void:
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.SLOW, 0.4)), "effect_duration")
	_assert_error(
		DataValidator.validate_ability(_with_effect(Effect.WEAKEN, 0.3)), "effect_duration"
	)
	assert_eq(
		DataValidator.validate_ability(_with_effect(Effect.SLOW, 0.4, 4.0)), [] as Array[String]
	)
	assert_eq(
		DataValidator.validate_ability(_with_effect(Effect.WEAKEN, 0.3, 5.0)), [] as Array[String]
	)


func test_slow_magnitude_is_below_one() -> void:
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.SLOW, 1.0, 4.0)), "slow")
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.SLOW, 0.0, 4.0)), "slow")


func test_weaken_magnitude_must_be_positive() -> void:
	_assert_error(DataValidator.validate_ability(_with_effect(Effect.WEAKEN, 0.0, 5.0)), "weaken")


func test_heal_and_knockback_take_no_duration() -> void:
	var heal := _heal()
	heal.effect_duration = 2.0
	_assert_error(DataValidator.validate_ability(heal), "act at once")
	var knockback := _with_effect(Effect.KNOCKBACK, 3.0, 2.0)
	_assert_error(DataValidator.validate_ability(knockback), "act at once")


func test_only_lasting_effects_are_statuses() -> void:
	var instant := [Effect.NONE, Effect.HEAL, Effect.KNOCKBACK]
	for effect: Effect in Effect.values():
		var a := AbilityData.new()
		a.effect = effect
		assert_eq(a.has_status_effect(), effect not in instant, str(effect))
