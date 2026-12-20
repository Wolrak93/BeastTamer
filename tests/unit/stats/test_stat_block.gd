extends GutTest
## Tests for StatBlock (Combat model v2 spec §3.2, §4.2).


func _values(value: int) -> Array[int]:
	var values: Array[int] = []
	values.resize(Stat.Type.size())
	values.fill(value)
	return values


func test_holds_given_values() -> void:
	var values := _values(10)
	values[Stat.Type.REFLEX] = 42
	var block := StatBlock.new(50, values, 1.5, 3.0, 0.9, 77)
	assert_eq(block.level, 50)
	assert_eq(block.level_factor, 1.5)
	assert_eq(block.move_speed, 3.0)
	assert_eq(block.cooldown_factor, 0.9)
	assert_eq(block.dodge_reference, 77)
	assert_eq(block.get_value(Stat.Type.REFLEX), 42)
	assert_eq(block.get_value(Stat.Type.HP), 10)


func test_keeps_its_own_copy_of_the_values() -> void:
	var values := _values(10)
	var block := StatBlock.new(1, values, 1.0, 4.0, 1.0, 10)
	values[Stat.Type.HP] = 99
	assert_eq(block.get_value(Stat.Type.HP), 10)


func test_compute_derives_speed_values_and_dodge_reference() -> void:
	var config := StatConfig.new()
	var block := StatBlock.compute(BeastSpeciesData.new(), 128, config)
	assert_almost_eq(block.move_speed, 4.4, 0.0001)
	assert_almost_eq(block.cooldown_factor, 1.0, 0.0001)
	assert_eq(block.dodge_reference, 112)


func test_compute_uses_the_species_speed() -> void:
	var species := BeastSpeciesData.new()
	species.base_speed = 60
	var block := StatBlock.compute(species, 128, StatConfig.new())
	assert_almost_eq(block.move_speed, 3.0900, 0.001)
	assert_almost_eq(block.cooldown_factor, 1.2, 0.0001)


func test_compute_uses_the_formula_per_stat() -> void:
	var species := BeastSpeciesData.new()
	species.base_strength = 130
	var config := StatConfig.new()
	var block := StatBlock.compute(species, 128, config)
	assert_eq(block.level, 128)
	assert_eq(block.get_value(Stat.Type.STRENGTH), 142)
	assert_eq(block.get_value(Stat.Type.TOUGHNESS), 112)
	assert_eq(block.get_value(Stat.Type.HP), 245)
	assert_almost_eq(block.level_factor, StatFormula.level_factor(128, config), 0.0001)


func test_compute_uses_the_placeholders() -> void:
	var species := BeastSpeciesData.new()
	species.base_strength = 130
	var config := StatConfig.new()
	config.training_placeholder = 63
	assert_eq(StatBlock.compute(species, 128, config).get_value(Stat.Type.STRENGTH), 174)


func test_compute_uses_given_ivs_and_training() -> void:
	var species := BeastSpeciesData.new()
	species.base_strength = 130
	var training := _values(0)
	training[Stat.Type.STRENGTH] = 63
	var block := StatBlock.compute(species, 128, StatConfig.new(), _values(31), training)
	assert_eq(block.get_value(Stat.Type.STRENGTH), 182)
	assert_eq(block.get_value(Stat.Type.TOUGHNESS), 120)
	assert_eq(block.get_value(Stat.Type.HP), 253)


func test_compute_uses_the_training_placeholder_when_only_ivs_are_given() -> void:
	var species := BeastSpeciesData.new()
	species.base_strength = 130
	var config := StatConfig.new()
	config.training_placeholder = 10
	var block := StatBlock.compute(species, 128, config, _values(31))
	assert_eq(block.get_value(Stat.Type.STRENGTH), 155)
	assert_eq(block.get_value(Stat.Type.TOUGHNESS), 125)
	assert_eq(block.get_value(Stat.Type.HP), 258)


func test_compute_derives_move_speed_from_the_real_speed() -> void:
	var config := StatConfig.new()
	var neutral := StatBlock.compute(BeastSpeciesData.new(), 128, config)
	var block := StatBlock.compute(BeastSpeciesData.new(), 128, config, _values(31))
	assert_eq(block.get_value(Stat.Type.SPEED), 120)
	assert_gt(block.move_speed, neutral.move_speed, "Speed 120 is above the reference 112")


func test_dodge_reference_and_level_factor_ignore_the_ivs() -> void:
	var config := StatConfig.new()
	var neutral := StatBlock.compute(BeastSpeciesData.new(), 128, config)
	var block := StatBlock.compute(BeastSpeciesData.new(), 128, config, _values(31), _values(63))
	assert_eq(block.dodge_reference, neutral.dodge_reference)
	assert_almost_eq(block.level_factor, neutral.level_factor, 0.000001)
