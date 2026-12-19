extends GutTest
## Tests for StatFormula (Combat model v2 spec §3.2–§4.2).

var _config := StatConfig.new()


func test_stat_at_level_128() -> void:
	assert_eq(StatFormula.stat(100, 15, 0, 128), 112)


func test_stat_bounds() -> void:
	assert_eq(StatFormula.stat(1, 0, 0, 1), 5)
	assert_eq(StatFormula.stat(255, 31, 63, 256), 609)


func test_hp_adds_level_and_bonus() -> void:
	assert_eq(StatFormula.hp(100, 15, 0, 128), 245)
	assert_eq(StatFormula.hp(1, 0, 0, 1), 11)
	assert_eq(StatFormula.hp(255, 31, 63, 256), 870)


func test_iv_and_training_raise_the_stat() -> void:
	assert_gt(StatFormula.stat(100, 31, 0, 128), StatFormula.stat(100, 0, 0, 128))
	assert_gt(StatFormula.stat(100, 15, 63, 128), StatFormula.stat(100, 15, 0, 128))


func test_stat_rounds_down() -> void:
	# (2 * 100 + 15) * 1 / 256 = 0.84 -> 0
	assert_eq(StatFormula.stat(100, 15, 0, 1), 5)


func test_reference_is_the_stat_of_an_average_beast() -> void:
	assert_eq(StatFormula.reference_stat(128, _config), 112)
	assert_eq(StatFormula.reference_hp(128, _config), 245)
	assert_eq(StatFormula.reference_hp(256, _config), 481)


func test_reference_ignores_the_training_placeholder() -> void:
	var config := StatConfig.new()
	config.training_placeholder = 63
	assert_eq(StatFormula.reference_stat(128, config), 112)


func test_level_factor_at_level_128() -> void:
	assert_almost_eq(StatFormula.level_factor(128, _config), 1.6415, 0.0001)


func test_level_factor_grows_like_reference_hp() -> void:
	var ratio := StatFormula.level_factor(256, _config) / StatFormula.level_factor(128, _config)
	assert_almost_eq(ratio, 481.0 / 245.0, 0.0001)


func test_level_factor_follows_damage_scale() -> void:
	var config := StatConfig.new()
	config.damage_scale = 1.0
	assert_almost_eq(StatFormula.level_factor(128, config), 2.45, 0.0001)


func test_move_speed_of_an_average_beast_is_the_base() -> void:
	assert_almost_eq(StatFormula.move_speed(112, 128, _config), 4.4, 0.0001)


func test_move_speed_follows_the_speed_ratio() -> void:
	assert_almost_eq(StatFormula.move_speed(72, 128, _config), 3.0900, 0.001)


func test_move_speed_is_clamped() -> void:
	assert_almost_eq(StatFormula.move_speed(5, 128, _config), 2.5, 0.0001)
	assert_almost_eq(StatFormula.move_speed(609, 128, _config), 6.5, 0.0001)


func test_move_speed_compares_with_the_own_level() -> void:
	for level in [1, 64, 256]:
		var average := StatFormula.reference_stat(level, _config)
		assert_almost_eq(StatFormula.move_speed(average, level, _config), 4.4, 0.0001, str(level))


func test_cooldown_factor_follows_the_speed_ratio_within_bounds() -> void:
	assert_almost_eq(StatFormula.cooldown_factor(112, 128, _config), 1.0, 0.0001)
	assert_almost_eq(StatFormula.cooldown_factor(92, 128, _config), 1.1034, 0.0005)
	assert_almost_eq(StatFormula.cooldown_factor(127, 128, _config), 0.9391, 0.0005)
	assert_almost_eq(StatFormula.cooldown_factor(72, 128, _config), 1.2, 0.0001)
	assert_almost_eq(StatFormula.cooldown_factor(609, 128, _config), 0.8, 0.0001)


func test_dodge_chance_compares_reflex_with_the_attacker_reference() -> void:
	assert_almost_eq(StatFormula.dodge_chance(10, 10), 0.5, 0.0001)
	assert_almost_eq(StatFormula.dodge_chance(30, 10), 0.75, 0.0001)
	assert_lt(StatFormula.dodge_chance(1, 1000000), 0.0001)
