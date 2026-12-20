extends GutTest
## Tests for XpConfig and DataValidator.validate_xp_config (Individual beasts spec §5).


func _errors(property: String, value: Variant) -> Array[String]:
	var config := XpConfig.new()
	config.set(property, value)
	return DataValidator.validate_xp_config(config)


func test_defaults_are_valid() -> void:
	assert_eq(DataValidator.validate_xp_config(XpConfig.new()), [] as Array[String])


func test_default_values() -> void:
	var config := XpConfig.new()
	assert_almost_eq(config.curve_scale, 3.0, 0.0001)
	assert_almost_eq(config.curve_exponent, 2.7, 0.0001)
	assert_almost_eq(config.xp_per_level, 50.0, 0.0001)
	assert_almost_eq(config.ratio_exponent, 1.0, 0.0001)
	assert_almost_eq(config.ratio_min, 0.25, 0.0001)
	assert_almost_eq(config.ratio_max, 2.0, 0.0001)
	assert_almost_eq(config.win_bonus, 1.5, 0.0001)
	assert_eq(config.starter_level, 5)


func test_curve_scale_must_be_positive() -> void:
	assert_gt(_errors("curve_scale", 0.0).size(), 0)


func test_curve_must_rise_with_every_level() -> void:
	assert_gt(_errors("curve_exponent", 0.0).size(), 0, "a flat curve")
	assert_gt(_errors("curve_exponent", 0.1).size(), 0, "floored steps of 0 XP")


func test_xp_per_level_must_be_positive() -> void:
	assert_eq(_errors("xp_per_level", 0.0).size(), 1)


func test_ratio_exponent_must_not_be_negative() -> void:
	assert_eq(_errors("ratio_exponent", -0.5).size(), 1)


func test_ratio_bounds_must_be_ordered_and_positive() -> void:
	assert_eq(_errors("ratio_min", 0.0).size(), 1)
	assert_eq(_errors("ratio_min", 3.0).size(), 1)


func test_win_bonus_must_be_at_least_1() -> void:
	assert_eq(_errors("win_bonus", 0.9).size(), 1)


func test_starter_level_must_be_a_valid_level() -> void:
	assert_eq(_errors("starter_level", 0).size(), 1)
	assert_eq(_errors("starter_level", 257).size(), 1)


func test_curve_must_stay_exact_in_json_saves() -> void:
	assert_eq(_errors("curve_exponent", 7.0).size(), 1, "3 · 256^7 is above 2^53")
	assert_eq(_errors("curve_exponent", 1000.0).size(), 1, "infinite")
