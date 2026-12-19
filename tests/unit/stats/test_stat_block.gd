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
