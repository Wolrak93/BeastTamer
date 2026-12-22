extends GutTest
## Tests for Sex (Breeding spec §3.2, §8.1).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	return rng


func test_random_is_female_or_male_with_equal_chance() -> void:
	var rng := _rng()
	var species := Fx.species()
	var counts := {Sex.Type.FEMALE: 0, Sex.Type.MALE: 0, Sex.Type.NONE: 0}
	for i in 1000:
		counts[Sex.random(species, rng)] += 1
	assert_eq(counts[Sex.Type.NONE], 0)
	assert_between(counts[Sex.Type.FEMALE], 440, 560)


func test_a_genderless_species_has_no_sex() -> void:
	var species := Fx.species()
	species.genderless = true
	assert_eq(Sex.random(species, _rng()), Sex.Type.NONE)


func test_matches_the_species() -> void:
	var species := Fx.species()
	assert_true(Sex.matches(Sex.Type.FEMALE, species))
	assert_true(Sex.matches(Sex.Type.MALE, species))
	assert_false(Sex.matches(Sex.Type.NONE, species))
	assert_false(Sex.matches(Sex.UNKNOWN, species))
	species.genderless = true
	assert_true(Sex.matches(Sex.Type.NONE, species))
	assert_false(Sex.matches(Sex.Type.MALE, species))


func test_ids_round_trip() -> void:
	assert_eq(Sex.to_id(Sex.Type.FEMALE), "female")
	assert_eq(Sex.to_id(Sex.Type.MALE), "male")
	assert_eq(Sex.to_id(Sex.Type.NONE), "none")
	for sex: int in Sex.Type.values():
		assert_eq(Sex.from_id(Sex.to_id(sex)), sex)


func test_unknown_ids() -> void:
	assert_eq(Sex.from_id("other"), Sex.UNKNOWN)
	assert_eq(Sex.from_id(null), Sex.UNKNOWN)
	assert_eq(Sex.from_id([1]), Sex.UNKNOWN)


func test_display_names() -> void:
	assert_eq(Sex.display_name(Sex.Type.FEMALE), "Female")
	assert_eq(Sex.display_name(Sex.Type.MALE), "Male")
	assert_eq(Sex.display_name(Sex.Type.NONE), "Genderless")


func test_the_genderless_species_of_the_roster() -> void:
	var ids := []
	for species in Roster.load_species():
		if species.genderless:
			ids.append(species.id)
	assert_eq(ids, [&"felsbrecher", &"funkenwerk"])
