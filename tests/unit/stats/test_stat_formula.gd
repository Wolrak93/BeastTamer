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
