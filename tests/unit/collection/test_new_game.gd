extends GutTest
## Tests for StarterCircle and NewGame (New game spec §3).

const LEAST_ADVANTAGE := 1.8

var _circle: StarterCircle


func before_all() -> void:
	_circle = load(StarterCircle.PATH)


func _ids(species: Array) -> Array:
	return species.map(func(s: BeastSpeciesData) -> StringName: return s.id)


func _create(starter: BeastSpeciesData, nickname := "", seed_value := 1) -> SaveData:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return NewGame.create_save(starter, nickname, 2, 5000, rng, StatConfig.new(), XpConfig.new())


func test_the_circle_holds_every_starter_once() -> void:
	var ids := _ids(_circle.species)
	assert_eq(ids, [&"wirrauge", &"zweihornwespe", &"knisterklotz", &"zeterling", &"irrwisch"])
	assert_eq(ids.size(), Roster.load_species(Roster.STARTER_DIR).size())


func test_each_starter_beats_two_and_loses_to_two() -> void:
	var wirrauge := _circle.species[0]
	assert_eq(_ids(_circle.beaten_by(wirrauge)), [&"zweihornwespe", &"knisterklotz"])
	assert_eq(_ids(_circle.winners_over(wirrauge)), [&"zeterling", &"irrwisch"])


func test_the_circle_agrees_with_the_type_chart() -> void:
	var chart := TypeChart.new(load("res://data/type_config.tres") as TypeConfig)
	for starter in _circle.species:
		for victim in _circle.beaten_by(starter):
			var best := 0.0
			for ability: AbilityData in [starter.basic_attack] + starter.specials:
				if ability.is_damaging():
					best = maxf(
						best,
						chart.get_multiplier(
							ability.damage_types, starter.creature_types, victim.creature_types
						)
					)
			assert_gt(best, LEAST_ADVANTAGE, "%s > %s" % [starter.id, victim.id])


func test_a_new_game_has_one_starter_in_the_first_slot() -> void:
	for starter in _circle.species:
		var save := _create(starter, "  Pip ")
		assert_eq(save.collection.size(), 1)
		var beast := save.collection.find(1)
		assert_eq(beast.species.id, starter.id)
		assert_eq(beast.level, XpConfig.new().starter_level)
		assert_eq(beast.nickname, "Pip", "cleaned")
		assert_eq(beast.sex == Sex.Type.NONE, starter.genderless)
		assert_eq(save.team, [1, 0] as Array[int])
		assert_eq([save.created_at, save.played_at], [5000, 5000])
		assert_eq(save.inventory.get_coins(), 0)
		assert_eq(save.inventory.count_of(&"cracked"), 3)


func test_starters_never_have_ailments() -> void:
	for seed_value in 200:
		var beast := _create(_circle.species[seed_value % 5], "", seed_value).collection.find(1)
		assert_eq(beast.get_defects().max(), 0, "seed %d" % seed_value)
