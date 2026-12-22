extends GutTest
## Tests for GeneticsConfig and its validation (Breeding spec §4.5).


func test_start_values() -> void:
	var config := GeneticsConfig.new()
	assert_almost_eq(config.mutation_chance, 0.01, 0.000001)
	assert_almost_eq(config.wild_broken_chance, 0.05, 0.000001)


func test_the_live_file_is_valid() -> void:
	var config := load(GeneticsConfig.PATH) as GeneticsConfig
	assert_not_null(config)
	assert_eq(DataValidator.validate_genetics_config(config), [] as Array[String])


func test_chances_must_be_between_0_and_1() -> void:
	var config := GeneticsConfig.new()
	config.mutation_chance = -0.1
	config.wild_broken_chance = 1.5
	var errors := DataValidator.validate_genetics_config(config)
	assert_eq(errors.size(), 2)
	assert_string_contains(errors[0], "mutation_chance")
	assert_string_contains(errors[1], "wild_broken_chance")


func test_appearance_start_values() -> void:
	var config := GeneticsConfig.new()
	assert_almost_eq(config.size_scale_min, 0.85, 0.000001)
	assert_almost_eq(config.size_scale_max, 1.15, 0.000001)
	assert_eq(config.special_colour_min, 29)


func test_the_size_range_must_be_positive_and_ordered() -> void:
	var config := GeneticsConfig.new()
	config.size_scale_min = 0.0
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1)
	config.size_scale_min = 1.2
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1, "above the maximum")


func test_the_special_colour_must_be_reachable() -> void:
	var config := GeneticsConfig.new()
	config.special_colour_min = 32
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1)
	config.special_colour_min = 0
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1, "every beast is special")


func test_egg_start_values_and_limits() -> void:
	var config := GeneticsConfig.new()
	assert_eq(config.incubation_seconds, 3600)
	assert_eq(config.child_level, 1)
	config.incubation_seconds = -1
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1)
	config.incubation_seconds = 0
	config.child_level = 0
	assert_eq(DataValidator.validate_genetics_config(config).size(), 1)
