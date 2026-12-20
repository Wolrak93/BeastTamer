extends GutTest
## Calibration of the XP pace (Individual beasts spec §5.3): won 2v2 battles at equal level take
## about 400 battles from level 1 to 256 and give 3–4 level-ups per win at level 5. Uses the live
## config, so retuning data/xp_config.tres is checked against the approved pace.

const Fx = preload("res://tests/helpers/fixtures.gd")
const XP_CONFIG_PATH := "res://data/xp_config.tres"


func _won_2v2_xp(level: int, config: XpConfig) -> int:
	var enemies: Array[int] = [level, level]
	return XpRules.battle_xp(level, enemies, true, config)


func test_three_to_four_level_ups_per_win_at_level_5() -> void:
	var stats := StatConfig.new()
	var xp: XpConfig = load(XP_CONFIG_PATH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var beast := BeastInstance.create(Fx.species(), 5, rng, stats, xp)
	var result := Progression.award(beast, _won_2v2_xp(5, xp), stats, xp)
	assert_between(result.get_levels_gained(), 3, 4)


func test_about_400_won_battles_from_level_1_to_256() -> void:
	var stats := StatConfig.new()
	var xp: XpConfig = load(XP_CONFIG_PATH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var beast := BeastInstance.create(Fx.species(), 1, rng, stats, xp)
	var battles := 0
	while beast.level < StatFormula.MAX_LEVEL and battles < 2000:
		Progression.award(beast, _won_2v2_xp(beast.level, xp), stats, xp)
		battles += 1
	assert_eq(beast.level, StatFormula.MAX_LEVEL)
	assert_between(battles, 350, 450)


func test_about_one_level_up_per_win_at_level_50() -> void:
	var stats := StatConfig.new()
	var xp: XpConfig = load(XP_CONFIG_PATH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var beast := BeastInstance.create(Fx.species(), 50, rng, stats, xp)
	var result := Progression.award(beast, _won_2v2_xp(50, xp), stats, xp)
	assert_between(result.get_levels_gained(), 1, 2)
