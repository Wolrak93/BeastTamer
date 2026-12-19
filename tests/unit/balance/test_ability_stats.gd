extends GutTest
## Tests for AbilityStats: per-ability results of a balance run (Cycle 2 spec §9).

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_win_rate_when_equipped() -> void:
	var stats := AbilityStats.new()
	stats.record_loadouts([[[&"a", &"b"], [&"c"]], [[&"d"]]], 0)
	stats.record_loadouts([[[&"a"]], [[&"b"]]], 1)
	assert_eq(stats.get_games(&"a"), 2)
	assert_almost_eq(stats.get_win_rate(&"a"), 0.5, 0.001)
	assert_almost_eq(stats.get_win_rate(&"b"), 1.0, 0.001)
	assert_almost_eq(stats.get_win_rate(&"c"), 1.0, 0.001)
	assert_eq(stats.get_games(&"d"), 1)
	assert_eq(stats.get_win_rate(&"d"), 0.0)


func test_draws_and_timeouts_count_as_games_without_win() -> void:
	var stats := AbilityStats.new()
	stats.record_loadouts([[[&"a"]], [[&"b"]]], BattleRules.DRAW)
	stats.record_loadouts([[[&"a"]], [[&"b"]]], BattleRules.ONGOING)
	assert_eq(stats.get_games(&"a"), 2)
	assert_eq(stats.get_win_rate(&"a"), 0.0)
	assert_eq(stats.get_win_rate(&"b"), 0.0)


func test_damage_per_battle_counts_battles_equipped() -> void:
	var stats := AbilityStats.new()
	stats.record_loadouts([[[&"a"]], [[&"b"]]], 0)
	stats.record_loadouts([[[&"a"]], [[&"b"]]], 0)
	stats.record_damage(&"a", 30)
	stats.record_damage(&"a", 50)
	assert_eq(stats.get_damage(&"a"), 80)
	assert_eq(stats.get_hits(&"a"), 2)
	assert_almost_eq(stats.get_damage_per_battle(&"a"), 40.0, 0.001)
	assert_eq(stats.get_damage_per_battle(&"b"), 0.0)


func test_healing_per_battle() -> void:
	var stats := AbilityStats.new()
	stats.record_loadouts([[[&"mend"]], [[&"b"]]], 0)
	stats.record_loadouts([[[&"mend"]], [[&"b"]]], 1)
	stats.record_healing(&"mend", 25)
	stats.record_healing(&"mend", 15)
	assert_almost_eq(stats.get_healing_per_battle(&"mend"), 20.0, 0.001)


func test_an_ability_never_equipped_has_no_rates() -> void:
	var stats := AbilityStats.new()
	stats.record_damage(&"stray", 10)
	assert_eq(stats.get_games(&"stray"), 0)
	assert_eq(stats.get_win_rate(&"stray"), 0.0)
	assert_eq(stats.get_damage_per_battle(&"stray"), 0.0)
	assert_eq(stats.get_healing_per_battle(&"stray"), 0.0)
	assert_false(stats.is_on_target(&"stray"))


func test_interrupts_are_counted() -> void:
	var stats := AbilityStats.new()
	stats.record_interrupt(&"water_jet")
	stats.record_interrupt(&"water_jet")
	assert_eq(stats.get_interrupts(&"water_jet"), 2)
	assert_eq(stats.get_interrupts(&"other"), 0)


func test_target_band_is_40_to_60_percent_inclusive() -> void:
	var stats := AbilityStats.new()
	_play(stats, &"low_edge", 2, 5)
	_play(stats, &"high_edge", 3, 5)
	_play(stats, &"too_weak", 1, 3)
	_play(stats, &"too_strong", 2, 3)
	assert_true(stats.is_on_target(&"low_edge"))
	assert_true(stats.is_on_target(&"high_edge"))
	assert_false(stats.is_on_target(&"too_weak"))
	assert_false(stats.is_on_target(&"too_strong"))


func test_report_sorts_by_win_rate_and_marks_outliers() -> void:
	var stats := AbilityStats.new()
	_play(stats, &"middle", 1, 2)
	_play(stats, &"best", 2, 2)
	stats.record_damage(&"stray", 5)
	var report := stats.report()
	assert_string_contains(report, "Win %")
	assert_lt(report.find("best"), report.find("middle"), "best win rate first")
	var best_line := _line_of(report, "best")
	var middle_line := _line_of(report, "middle")
	assert_true(best_line.ends_with("*"), "100 % is outside the band")
	assert_false(middle_line.ends_with("*"), "50 % is inside the band")
	assert_string_contains(_line_of(report, "stray"), "-", "no win rate without games")
	assert_false(_line_of(report, "stray").ends_with("*"), "never equipped = no outlier")


func test_team_loadouts_list_basic_attack_then_loadout() -> void:
	var alpha := Fx.species_with_pool(&"alpha", 4, 2)
	var beta := Fx.species_with_pool(&"beta", 4, 2)
	var own := TeamSetup.new()
	own.members.assign([TeamMember.of(alpha, [alpha.ability_pool[3]])])
	var enemy := TeamSetup.new()
	enemy.members.assign([TeamMember.of(beta)])
	var setup := BattleSetup.new()
	setup.teams.assign([own, enemy])
	var expected := [
		[[alpha.basic_attack.id, &"alpha_3"]],
		[[beta.basic_attack.id, &"beta_0", &"beta_1"]],
	]
	assert_eq(AbilityStats.team_loadouts(setup), expected, "empty loadout = default loadout")


## [param games] battles with [param id] equipped on team 0, team 0 winning [param wins].
func _play(stats: AbilityStats, id: StringName, wins: int, games: int) -> void:
	for i in games:
		stats.record_loadouts([[[id]], [[]]], 0 if i < wins else 1)


func _line_of(report: String, id: String) -> String:
	for line in report.split("\n"):
		if line.begins_with(id + " "):
			return line
	return ""
