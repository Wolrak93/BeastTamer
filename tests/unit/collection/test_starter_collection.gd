extends GutTest
## Tests for StarterCollection (Individual beasts spec §6.6).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _create(roster: Array, team_size: int) -> SaveData:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	return StarterCollection.create_save(
		roster, team_size, 5000, rng, StatConfig.new(), XpConfig.new()
	)


func _roster() -> Array:
	var first := Fx.species_with_pool(&"first", 6, 4)
	var dummy := Fx.dummy_species()
	var second := Fx.species_with_pool(&"second", 6, 4)
	return [first, dummy, second]


func test_one_beast_per_species_at_the_starter_level() -> void:
	var save := _create(_roster(), 2)
	var beasts := save.collection.get_beasts()
	assert_eq(beasts.size(), 2, "the training dummy is skipped")
	assert_eq(beasts[0].species.id, &"first")
	assert_eq(beasts[1].species.id, &"second")
	assert_eq(beasts[0].id, 1)
	assert_eq(beasts[1].id, 2)
	for beast in beasts:
		assert_eq(beast.level, XpConfig.new().starter_level)
		assert_eq(beast.xp, XpRules.total_xp(beast.level, XpConfig.new()))


func test_the_team_is_the_first_beasts() -> void:
	assert_eq(_create(_roster(), 1).team, [1] as Array[int])
	assert_eq(_create(_roster(), 2).team, [1, 2] as Array[int])


func test_a_team_larger_than_the_collection_gets_empty_slots() -> void:
	assert_eq(_create(_roster(), 3).team, [1, 2, 0] as Array[int])


func test_times_are_now() -> void:
	var save := _create(_roster(), 2)
	assert_eq(save.created_at, 5000)
	assert_eq(save.played_at, 5000)


func test_the_real_roster_gives_six_beasts() -> void:
	var save := _create(Roster.load_species(), 2)
	assert_eq(save.collection.size(), 6)
