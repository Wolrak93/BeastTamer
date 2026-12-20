extends GutTest
## Tests for LevelUpResult.get_summary, the level-up line of the result panel (Individual beasts
## spec §7.2).


func test_no_level_up_gives_no_line() -> void:
	assert_eq(LevelUpResult.new(7).get_summary(), "")


func test_levels_and_training_in_one_stat() -> void:
	var result := LevelUpResult.new(7)
	result.new_level = 9
	result.training[Stat.Type.STRENGTH] = 2
	assert_eq(result.get_summary(), "Level 7 → 9, +2 training (Strength)")


func test_training_in_several_stats_lists_each() -> void:
	var result := LevelUpResult.new(7)
	result.new_level = 9
	result.training[Stat.Type.STRENGTH] = 1
	result.training[Stat.Type.SPEED] = 1
	assert_eq(result.get_summary(), "Level 7 → 9, +2 training (Strength 1, Speed 1)")


func test_banked_points_are_named() -> void:
	var result := LevelUpResult.new(50)
	result.new_level = 52
	result.training[Stat.Type.HP] = 1
	result.banked = 1
	assert_eq(result.get_summary(), "Level 50 → 52, +1 training (HP), +1 banked")


func test_levels_without_training_show_only_the_levels() -> void:
	var result := LevelUpResult.new(201)
	result.new_level = 202
	assert_eq(result.get_summary(), "Level 201 → 202")
