extends GutTest
## Tests for XpRules (Individual beasts spec §5.1, §5.2). Curve values: floor(3 · L^2.7) − 3.


func _levels(values: Array) -> Array[int]:
	var levels: Array[int] = []
	levels.assign(values)
	return levels


func test_total_xp_follows_the_curve() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.total_xp(1, config), 0)
	assert_eq(XpRules.total_xp(2, config), 16)
	assert_eq(XpRules.total_xp(5, config), 228)
	assert_eq(XpRules.total_xp(10, config), 1500)
	assert_eq(XpRules.total_xp(50, config), 115965)
	assert_eq(XpRules.total_xp(256, config), 9536061)


func test_total_xp_rises_with_every_level() -> void:
	var config := XpConfig.new()
	var flat := 0
	for level in range(2, 257):
		if XpRules.total_xp(level, config) <= XpRules.total_xp(level - 1, config):
			flat += 1
	assert_eq(flat, 0)


func test_level_for_xp_is_the_highest_level_reached() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.level_for_xp(0, config), 1)
	assert_eq(XpRules.level_for_xp(15, config), 1)
	assert_eq(XpRules.level_for_xp(16, config), 2)
	assert_eq(XpRules.level_for_xp(227, config), 4)
	assert_eq(XpRules.level_for_xp(228, config), 5)
	assert_eq(XpRules.level_for_xp(978, config), 8)


func test_level_for_xp_stays_within_1_to_256() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.level_for_xp(-5, config), 1)
	assert_eq(XpRules.level_for_xp(9536061, config), 256)
	assert_eq(XpRules.level_for_xp(99999999, config), 256)


func test_battle_xp_for_an_equal_enemy() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(50, _levels([50]), false, config), 2500)


func test_battle_xp_win_bonus_applies_to_the_total() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(50, _levels([50, 50]), true, config), 7500)
	assert_eq(XpRules.battle_xp(5, _levels([5, 5]), true, config), 750)


func test_battle_xp_grows_with_the_level_ratio() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(40, _levels([50]), false, config), 3125, "ratio 1.25")


func test_battle_xp_ratio_is_clamped() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(10, _levels([50]), false, config), 5000, "ratio 5 -> 2")
	assert_eq(XpRules.battle_xp(100, _levels([10]), false, config), 125, "ratio 0.1 -> 0.25")


func test_battle_xp_without_defeated_enemies_is_zero() -> void:
	var config := XpConfig.new()
	assert_eq(XpRules.battle_xp(30, _levels([]), true, config), 0)
	assert_eq(XpRules.battle_xp(30, _levels([]), false, config), 0)


func test_level_progress_fills_the_bar_within_a_level() -> void:
	var config := XpConfig.new()
	var start := XpRules.total_xp(5, config)
	var span := XpRules.total_xp(6, config) - start
	assert_eq(XpRules.level_progress(start, 5, config), 0.0)
	assert_almost_eq(XpRules.level_progress(start + span / 2, 5, config), 0.5, 0.01)
	assert_lt(XpRules.level_progress(start + span - 1, 5, config), 1.0)
	var top := XpRules.total_xp(StatFormula.MAX_LEVEL, config)
	assert_eq(XpRules.level_progress(top, StatFormula.MAX_LEVEL, config), 1.0, "full at 256")
