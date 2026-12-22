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
