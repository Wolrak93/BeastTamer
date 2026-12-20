extends GutTest
## Tests for Progression.award and LevelUpResult (Individual beasts spec §5.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _stats: StatConfig
var _xp: XpConfig


func before_each() -> void:
	_stats = StatConfig.new()
	_xp = XpConfig.new()


func _beast(level: int) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	return BeastInstance.create(Fx.species(), level, rng, _stats, _xp)


func test_a_new_result_has_no_changes() -> void:
	var result := LevelUpResult.new(7)
	assert_eq(result.old_level, 7)
	assert_eq(result.new_level, 7)
	assert_eq(result.get_levels_gained(), 0)
	assert_eq(result.xp_gained, 0)
	assert_eq(result.training, [0, 0, 0, 0, 0, 0, 0, 0, 0] as Array[int])
	assert_eq(result.banked, 0)


func test_award_raises_the_level_and_hands_out_training() -> void:
	var beast := _beast(5)
	var result := Progression.award(beast, 750, _stats, _xp)
	assert_eq(beast.xp, 978)
	assert_eq(beast.level, 8)
	assert_eq(result.old_level, 5)
	assert_eq(result.new_level, 8)
	assert_eq(result.get_levels_gained(), 3)
	assert_eq(result.xp_gained, 750)
	assert_eq(result.training[Stat.Type.HP], 3)
	assert_eq(result.banked, 0)
	assert_eq(beast.training[Stat.Type.HP], 7)


func test_award_below_the_next_level_only_adds_xp() -> void:
	var beast := _beast(5)
	var result := Progression.award(beast, 100, _stats, _xp)
	assert_eq(beast.xp, 328)
	assert_eq(beast.level, 5)
	assert_eq(result.get_levels_gained(), 0)
	assert_eq(result.xp_gained, 100)


func test_zero_or_negative_xp_change_nothing() -> void:
	var beast := _beast(5)
	assert_eq(Progression.award(beast, 0, _stats, _xp).xp_gained, 0)
	assert_eq(Progression.award(beast, -500, _stats, _xp).xp_gained, 0)
	assert_eq(beast.xp, 228)
	assert_eq(beast.level, 5)


func test_xp_stop_at_level_256() -> void:
	var beast := _beast(255)
	var result := Progression.award(beast, 99999999, _stats, _xp)
	assert_eq(beast.level, 256)
	assert_eq(beast.xp, XpRules.total_xp(256, _xp))
	assert_eq(result.xp_gained, XpRules.total_xp(256, _xp) - XpRules.total_xp(255, _xp))
	var again := Progression.award(beast, 5000, _stats, _xp)
	assert_eq(again.xp_gained, 0)
	assert_eq(beast.level, 256)


func test_levels_above_200_give_no_training() -> void:
	var beast := _beast(200)
	var target := XpRules.total_xp(203, _xp)
	var result := Progression.award(beast, target - beast.xp, _stats, _xp)
	assert_eq(result.new_level, 203)
	assert_eq(result.training, [0, 0, 0, 0, 0, 0, 0, 0, 0] as Array[int])
	assert_eq(result.banked, 0)


func test_points_for_a_full_focus_are_counted_as_banked() -> void:
	var beast := _beast(5)
	beast.training[beast.focus] = _stats.training_max
	var result := Progression.award(beast, 750, _stats, _xp)
	assert_eq(result.banked, 3)
	assert_eq(beast.banked_points, 3)


func test_a_beast_with_too_few_xp_keeps_its_level() -> void:
	var beast := _beast(10)
	beast.xp = 0
	var result := Progression.award(beast, 500, _stats, _xp)
	assert_eq(beast.level, 10, "never lowered")
	assert_eq(result.get_levels_gained(), 0)
	assert_eq(beast.xp, 500)


func test_huge_xp_do_not_overflow() -> void:
	var beast := _beast(5)
	var result := Progression.award(beast, 9223372036854775807, _stats, _xp)
	assert_eq(beast.level, 256)
	assert_eq(beast.xp, XpRules.total_xp(256, _xp))
	assert_eq(result.xp_gained, XpRules.total_xp(256, _xp) - 228)
