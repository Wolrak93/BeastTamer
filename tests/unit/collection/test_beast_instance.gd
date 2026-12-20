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


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_create_builds_a_beast_at_the_level() -> void:
	var config := StatConfig.new()
	var species := Fx.species_with_pool(&"pooled", 6, 4)
	var beast := BeastInstance.create(species, 64, _rng(1), config, XpConfig.new())
	assert_eq(beast.id, 0)
	assert_same(beast.species, species)
	assert_eq(beast.level, 64)
	assert_eq(beast.xp, XpRules.total_xp(64, XpConfig.new()), "the XP of its level")
	assert_eq(beast.genome.get_group_ids().size(), GeneGroups.layout().size())
	assert_eq(_sum(beast.training) + beast.banked_points, 63)


func test_create_uses_the_automatic_training() -> void:
	var config := StatConfig.new()
	var beast := BeastInstance.create(Fx.species(), 100, _rng(1), config, XpConfig.new())
	var expected := BeastInstance.new()
	expected.species = beast.species
	expected.level = 100
	TrainingRules.apply_automatic(expected, config)
	assert_eq(beast.training, expected.training)
	assert_eq(beast.focus, expected.focus)
	assert_eq(beast.banked_points, expected.banked_points)


func test_create_spells_out_the_default_loadout_as_a_copy() -> void:
	var species := Fx.species_with_pool(&"pooled", 6, 4)
	var beast := BeastInstance.create(species, 5, _rng(1), StatConfig.new(), XpConfig.new())
	assert_eq(beast.loadout, species.specials)
	beast.loadout.clear()
	assert_eq(species.specials.size(), 4, "the species keeps its default loadout")


func test_create_leaves_the_loadout_empty_without_a_pool() -> void:
	var beast := BeastInstance.create(Fx.species(), 5, _rng(1), StatConfig.new(), XpConfig.new())
	assert_true(beast.loadout.is_empty())


func test_create_is_reproducible_with_the_same_seed() -> void:
	var config := StatConfig.new()
	var first := BeastInstance.create(Fx.species(), 30, _rng(9), config, XpConfig.new())
	var second := BeastInstance.create(Fx.species(), 30, _rng(9), config, XpConfig.new())
	assert_eq(first.get_ivs(), second.get_ivs())


func test_training_invariant_holds_over_every_level_up() -> void:
	var config := StatConfig.new()
	var rng := _rng(99)
	var beast := BeastInstance.create(Fx.species(), 1, rng, config, XpConfig.new())
	var broken := 0
	while beast.level < StatFormula.MAX_LEVEL:
		if rng.randf() < 0.1:
			beast.set_focus(rng.randi_range(0, Stat.Type.size() - 1), config)
		beast.level_up(config)
		var expected := TrainingRules.budget(beast.level, config)
		var over_max := beast.training.any(func(v: int) -> bool: return v > config.training_max)
		if _sum(beast.training) + beast.banked_points != expected or over_max:
			broken += 1
	assert_eq(broken, 0, "levels where the training invariant was broken")
	assert_eq(_sum(beast.training) + beast.banked_points, 199)
