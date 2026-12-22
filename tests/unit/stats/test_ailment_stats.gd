extends GutTest
## Tests for stats weakened by ailments (Breeding spec §5).


func _defects(stat: int, count: int) -> Array[int]:
	var defects: Array[int] = []
	defects.resize(Stat.Type.size())
	defects.fill(0)
	defects[stat] = count
	return defects


func test_every_defective_gene_costs_the_penalty() -> void:
	var config := StatConfig.new()
	var values := []
	for count in 5:
		values.append(StatFormula.weakened(200, count, config))
	assert_eq(values, [200, 180, 160, 140, 120])


func test_the_result_is_rounded_and_at_least_1() -> void:
	var config := StatConfig.new()
	assert_eq(StatFormula.weakened(112, 1, config), 101, "100.8")
	assert_eq(StatFormula.weakened(6, 1, config), 5, "5.4: level 1")
	assert_eq(StatFormula.weakened(1, 4, config), 1)


func test_compute_weakens_only_the_stat_with_the_ailment() -> void:
	var config := StatConfig.new()
	var species := BeastSpeciesData.new()
	var healthy := StatBlock.compute(species, 128, config)
	var ill := StatBlock.compute(species, 128, config, [], [], _defects(Stat.Type.AGILITY, 2))
	for stat in Stat.all():
		var expected := healthy.get_value(stat)
		if stat == Stat.Type.AGILITY:
			expected = StatFormula.weakened(expected, 2, config)
			assert_lt(expected, healthy.get_value(stat))
		assert_eq(ill.get_value(stat), expected, Stat.display_name(stat))


func test_a_speed_ailment_slows_moves_and_cooldowns() -> void:
	var config := StatConfig.new()
	var species := BeastSpeciesData.new()
	var healthy := StatBlock.compute(species, 128, config)
	var ill := StatBlock.compute(species, 128, config, [], [], _defects(Stat.Type.SPEED, 1))
	assert_lt(ill.move_speed, healthy.move_speed)
	assert_gt(ill.cooldown_factor, healthy.cooldown_factor)
	assert_eq(ill.dodge_reference, healthy.dodge_reference)
	assert_eq(ill.level_factor, healthy.level_factor)
