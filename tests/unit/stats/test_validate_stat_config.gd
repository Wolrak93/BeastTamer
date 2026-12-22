extends GutTest
## Tests for DataValidator.validate_stat_config (Combat model v2 spec §3, §4.2).


func _errors(property: String, value: Variant) -> Array[String]:
	var config := StatConfig.new()
	config.set(property, value)
	return DataValidator.validate_stat_config(config)


func test_defaults_are_valid() -> void:
	assert_eq(DataValidator.validate_stat_config(StatConfig.new()), [] as Array[String])


func test_default_values_match_the_spec() -> void:
	var config := StatConfig.new()
	assert_eq(config.reference_base, 100)
	assert_eq(config.iv_placeholder, 15)
	assert_eq(config.training_placeholder, 0)
	assert_almost_eq(config.damage_scale, 0.67, 0.0001)
	assert_eq(config.default_level, 128)


func test_reference_base_must_be_a_valid_base_value() -> void:
	assert_eq(_errors("reference_base", 0).size(), 1)
	assert_eq(_errors("reference_base", 256).size(), 1)


func test_iv_placeholder_must_be_a_valid_iv() -> void:
	assert_eq(_errors("iv_placeholder", -1).size(), 1)
	assert_eq(_errors("iv_placeholder", 32).size(), 1)


func test_training_placeholder_must_be_a_valid_training_value() -> void:
	assert_eq(_errors("training_placeholder", -1).size(), 1)
	assert_eq(_errors("training_placeholder", 64).size(), 1)


func test_damage_scale_must_be_positive() -> void:
	assert_eq(_errors("damage_scale", 0.0).size(), 1)


func test_default_level_must_be_a_valid_level() -> void:
	assert_eq(_errors("default_level", 0).size(), 1)
	assert_eq(_errors("default_level", 257).size(), 1)


func test_speed_defaults_match_the_plan() -> void:
	var config := StatConfig.new()
	assert_almost_eq(config.base_move_speed, 4.4, 0.0001)
	assert_almost_eq(config.move_exponent, 0.8, 0.0001)
	assert_almost_eq(config.move_min, 2.5, 0.0001)
	assert_almost_eq(config.move_max, 6.5, 0.0001)
	assert_almost_eq(config.cooldown_exponent, 0.5, 0.0001)
	assert_almost_eq(config.cooldown_min, 0.8, 0.0001)
	assert_almost_eq(config.cooldown_max, 1.2, 0.0001)


func test_move_values_must_make_sense() -> void:
	assert_eq(_errors("base_move_speed", 0.0).size(), 1)
	assert_eq(_errors("move_exponent", -0.1).size(), 1)
	assert_eq(_errors("move_min", 0.0).size(), 1)
	assert_eq(_errors("move_min", 7.0).size(), 1, "min above max")


func test_cooldown_values_must_make_sense() -> void:
	assert_eq(_errors("cooldown_exponent", -0.1).size(), 1)
	assert_eq(_errors("cooldown_min", 0.0).size(), 1)
	assert_eq(_errors("cooldown_min", 1.3).size(), 1, "min above max")


func test_training_defaults_match_the_spec() -> void:
	var config := StatConfig.new()
	assert_eq(config.training_max, 63)
	assert_eq(config.training_last_level, 200)


func test_training_max_must_be_a_valid_training_value() -> void:
	assert_eq(_errors("training_max", -1).size(), 1)
	assert_eq(_errors("training_max", 64).size(), 1)


func test_training_last_level_must_be_a_valid_level() -> void:
	assert_eq(_errors("training_last_level", 0).size(), 1)
	assert_eq(_errors("training_last_level", 257).size(), 1)


func test_ailments_must_leave_something_of_a_stat() -> void:
	assert_almost_eq(StatConfig.new().ailment_penalty, 0.1, 0.0001)
	assert_eq(_errors("ailment_penalty", -0.1).size(), 1)
	assert_eq(_errors("ailment_penalty", 0.25).size(), 1, "four genes would cost everything")
	assert_eq(_errors("ailment_penalty", 0.2).size(), 0)
