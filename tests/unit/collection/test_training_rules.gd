extends GutTest
## Tests for TrainingRules (Individual beasts spec §4.2, §4.3).


## Felsbrecher's base values: focus order Toughness, HP, Strength, Agility.
func _rock() -> BeastSpeciesData:
	var species := BeastSpeciesData.new()
	species.base_hp = 130
	species.base_strength = 130
	species.base_toughness = 140
	species.base_precision = 80
	species.base_agility = 120
	species.base_willpower = 60
	species.base_resolve = 120
	species.base_speed = 60
	species.base_reflex = 60
	return species


func test_budget_is_one_point_per_level_up_up_to_level_200() -> void:
	var config := StatConfig.new()
	assert_eq(TrainingRules.budget(1, config), 0)
	assert_eq(TrainingRules.budget(5, config), 4)
	assert_eq(TrainingRules.budget(200, config), 199)
	assert_eq(TrainingRules.budget(201, config), 199)
	assert_eq(TrainingRules.budget(256, config), 199)


func test_budget_follows_the_config() -> void:
	var config := StatConfig.new()
	config.training_last_level = 50
	assert_eq(TrainingRules.budget(40, config), 39)
	assert_eq(TrainingRules.budget(120, config), 49)


func test_focus_order_takes_the_four_highest_base_values() -> void:
	var order := TrainingRules.focus_order(_rock())
	assert_eq(order, [Stat.Type.TOUGHNESS, Stat.Type.HP, Stat.Type.STRENGTH, Stat.Type.AGILITY])


func test_focus_order_breaks_ties_by_stat_order() -> void:
	var species := BeastSpeciesData.new()
	species.base_reflex = 150
	assert_eq(
		TrainingRules.focus_order(species),
		[Stat.Type.REFLEX, Stat.Type.HP, Stat.Type.STRENGTH, Stat.Type.TOUGHNESS]
	)


## [Toughness, HP, Strength, Agility, banked, focus] after the automatic distribution at
## [param level].
func _auto(level: int, config: StatConfig) -> Array:
	var beast := BeastInstance.new()
	beast.species = _rock()
	beast.level = level
	TrainingRules.apply_automatic(beast, config)
	var spent := 0
	for value in beast.training:
		spent += value
	var expected_spent := (
		beast.training[Stat.Type.TOUGHNESS]
		+ beast.training[Stat.Type.HP]
		+ beast.training[Stat.Type.STRENGTH]
		+ beast.training[Stat.Type.AGILITY]
	)
	assert_eq(spent, expected_spent, "only the four focus-order stats get points")
	return [
		beast.training[Stat.Type.TOUGHNESS],
		beast.training[Stat.Type.HP],
		beast.training[Stat.Type.STRENGTH],
		beast.training[Stat.Type.AGILITY],
		beast.banked_points,
		beast.focus,
	]


func test_automatic_training_at_low_levels() -> void:
	var config := StatConfig.new()
	assert_eq(_auto(1, config), [0, 0, 0, 0, 0, Stat.Type.TOUGHNESS])
	assert_eq(_auto(5, config), [4, 0, 0, 0, 0, Stat.Type.TOUGHNESS])


func test_automatic_training_fills_the_stats_one_after_another() -> void:
	var config := StatConfig.new()
	assert_eq(_auto(64, config), [63, 0, 0, 0, 0, Stat.Type.HP])
	assert_eq(_auto(100, config), [63, 36, 0, 0, 0, Stat.Type.HP])


func test_automatic_training_puts_the_rest_into_the_fourth_stat() -> void:
	var config := StatConfig.new()
	assert_eq(_auto(200, config), [63, 63, 63, 10, 0, Stat.Type.AGILITY])
	assert_eq(_auto(256, config), [63, 63, 63, 10, 0, Stat.Type.AGILITY])


func test_automatic_training_banks_what_fits_nowhere() -> void:
	var config := StatConfig.new()
	config.training_max = 10
	assert_eq(_auto(100, config), [10, 10, 10, 10, 59, Stat.Type.AGILITY])


func test_automatic_training_without_room_banks_everything() -> void:
	var config := StatConfig.new()
	config.training_max = 0
	assert_eq(_auto(50, config), [0, 0, 0, 0, 49, Stat.Type.AGILITY])


func test_automatic_training_replaces_earlier_training() -> void:
	var beast := BeastInstance.new()
	beast.species = _rock()
	beast.level = 5
	beast.training[Stat.Type.SPEED] = 20
	beast.banked_points = 3
	var training := beast.training
	TrainingRules.apply_automatic(beast, StatConfig.new())
	assert_same(beast.training, training, "the beast keeps its array")
	assert_eq(beast.training[Stat.Type.SPEED], 0)
	assert_eq(beast.training[Stat.Type.TOUGHNESS], 4)
	assert_eq(beast.banked_points, 0)
