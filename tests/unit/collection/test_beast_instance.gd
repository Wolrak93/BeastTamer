extends GutTest
## Tests for BeastInstance (Individual beasts spec §4.2, §6.1).

const Fx = preload("res://tests/helpers/fixtures.gd")


## A level-1 beast of [param species] with no training.
func _beast(species: BeastSpeciesData = null) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.species = species if species != null else Fx.species()
	return beast


func _sum(values: Array[int]) -> int:
	var total := 0
	for value in values:
		total += value
	return total


func test_a_new_beast_starts_empty() -> void:
	var beast := BeastInstance.new()
	assert_eq(beast.id, 0)
	assert_eq(beast.level, 1)
	assert_eq(beast.xp, 0)
	assert_eq(beast.nickname, "")
	assert_eq(beast.training.size(), Stat.Type.size())
	assert_eq(_sum(beast.training), 0)
	assert_eq(beast.focus, Stat.Type.HP)
	assert_eq(beast.banked_points, 0)
	assert_true(beast.loadout.is_empty())
	assert_eq(beast.get_ivs(), [0, 0, 0, 0, 0, 0, 0, 0, 0] as Array[int], "empty genome")


func test_display_name_falls_back_to_the_species() -> void:
	var beast := _beast()
	assert_eq(beast.get_display_name(), "Test Beast")
	beast.nickname = "Rocky"
	assert_eq(beast.get_display_name(), "Rocky")


func test_ivs_come_from_the_genome() -> void:
	var beast := _beast()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	beast.genome = Genome.random(rng)
	assert_eq(beast.get_ivs(), beast.genome.get_ivs())


func test_empty_loadout_means_the_default_loadout() -> void:
	var species := Fx.species_with_pool(&"pooled", 6, 4)
	var beast := _beast(species)
	assert_eq(beast.get_loadout(), species.specials)
	beast.loadout.assign([species.ability_pool[5]])
	assert_eq(beast.get_loadout(), [species.ability_pool[5]] as Array[AbilityData])


func test_level_up_gives_the_point_to_the_focus() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.focus = Stat.Type.SPEED
	assert_eq(beast.level_up(config), Stat.Type.SPEED)
	assert_eq(beast.level, 2)
	assert_eq(beast.training[Stat.Type.SPEED], 1)
	assert_eq(beast.banked_points, 0)


func test_level_up_banks_the_point_when_the_focus_is_full() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.focus = Stat.Type.SPEED
	beast.training[Stat.Type.SPEED] = 63
	assert_eq(beast.level_up(config), BeastInstance.TRAINING_BANKED)
	assert_eq(beast.training[Stat.Type.SPEED], 63)
	assert_eq(beast.banked_points, 1)


func test_level_up_above_the_last_training_level_gives_no_point() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.level = 200
	assert_eq(beast.level_up(config), BeastInstance.NO_TRAINING)
	assert_eq(beast.level, 201)
	assert_eq(_sum(beast.training) + beast.banked_points, 0)


func test_level_up_to_the_last_training_level_still_gives_a_point() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.level = 199
	assert_eq(beast.level_up(config), Stat.Type.HP)
	assert_eq(beast.level, 200)


func test_set_focus_moves_banked_points_into_the_new_focus() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.banked_points = 10
	beast.training[Stat.Type.REFLEX] = 58
	beast.set_focus(Stat.Type.REFLEX, config)
	assert_eq(beast.focus, Stat.Type.REFLEX)
	assert_eq(beast.training[Stat.Type.REFLEX], 63)
	assert_eq(beast.banked_points, 5)


func test_set_focus_on_a_full_stat_keeps_the_points_banked() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.banked_points = 4
	beast.training[Stat.Type.AGILITY] = 63
	beast.set_focus(Stat.Type.AGILITY, config)
	assert_eq(beast.focus, Stat.Type.AGILITY)
	assert_eq(beast.training[Stat.Type.AGILITY], 63)
	assert_eq(beast.banked_points, 4)


func test_set_focus_without_banked_points_changes_only_the_focus() -> void:
	var config := StatConfig.new()
	var beast := _beast()
	beast.set_focus(Stat.Type.WILLPOWER, config)
	assert_eq(beast.focus, Stat.Type.WILLPOWER)
	assert_eq(_sum(beast.training), 0)
