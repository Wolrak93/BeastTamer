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
