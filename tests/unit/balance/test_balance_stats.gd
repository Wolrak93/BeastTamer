extends GutTest
## Tests for BalanceStats: match-ups of an AI-vs-AI balance run and the per-beast summary.


func test_matchups_pit_every_lineup_against_every_disjoint_lineup_from_both_sides() -> void:
	var matchups := BalanceStats.matchups([&"a", &"b", &"c", &"d"], 2)
	# Line-ups: ab ac ad bc bd cd; disjoint pairs: ab-cd, ac-bd, ad-bc; both sides each.
	assert_eq(matchups.size(), 6)
	for matchup: Array in matchups:
		var team_a: Array = matchup[0]
		var team_b: Array = matchup[1]
		assert_eq(team_a.size(), 2)
		for id in team_a:
			assert_false(team_b.has(id), "no beast on both sides")
	assert_true(matchups.has([[&"a", &"b"], [&"c", &"d"]]))
	assert_true(matchups.has([[&"c", &"d"], [&"a", &"b"]]))


func test_matchups_with_single_beasts() -> void:
	assert_eq(BalanceStats.matchups([&"a", &"b", &"c"], 1).size(), 6)


func test_win_rate_per_beast() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a", &"b"], [&"c", &"d"]], 0, 20.0)
	stats.record_battle([[&"c", &"d"], [&"a", &"b"]], 1, 30.0)
	stats.record_battle([[&"a", &"c"], [&"b", &"d"]], 1, 10.0)
	assert_eq(stats.get_games(&"a"), 3)
	assert_almost_eq(stats.get_win_rate(&"a"), 2.0 / 3.0, 0.001)
	assert_almost_eq(stats.get_win_rate(&"d"), 1.0 / 3.0, 0.001)
	assert_almost_eq(stats.get_average_duration(), 20.0, 0.001)


func test_draws_and_timeouts_count_as_games_without_win() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], BattleRules.DRAW, 10.0)
	stats.record_battle([[&"a"], [&"b"]], BattleRules.ONGOING, 120.0)
	assert_eq(stats.get_games(&"a"), 2)
	assert_eq(stats.get_win_rate(&"a"), 0.0)
	assert_eq(stats.get_timeouts(), 1)
	assert_eq(stats.get_battle_count(), 2)


func test_damage_per_battle() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	stats.record_damage(&"a", 30)
	stats.record_damage(&"a", 50)
	assert_almost_eq(stats.get_damage_per_battle(&"a"), 40.0, 0.001)
	assert_eq(stats.get_damage_per_battle(&"b"), 0.0)


func test_report_lists_every_beast() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"alpha"], [&"beta"]], 0, 12.0)
	var report := stats.report()
	assert_string_contains(report, "alpha")
	assert_string_contains(report, "beta")
	assert_string_contains(report, "Battles: 1")


func test_damage_taken_per_battle() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	stats.record_damage_taken(&"b", 70)
	assert_almost_eq(stats.get_damage_taken_per_battle(&"b"), 70.0, 0.001)


func test_report_includes_the_ability_table() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	stats.abilities.record_loadouts([[[&"fire_breath"]], [[&"bite"]]], 0)
	stats.abilities.record_damage(&"fire_breath", 25)
	var report := stats.report()
	assert_string_contains(report, "fire_breath")
	assert_string_contains(report, "win rate when equipped")


func test_healing_per_battle_per_beast() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	stats.record_battle([[&"a"], [&"b"]], 1, 10.0)
	stats.record_healing(&"a", 30)
	stats.record_healing(&"a", 10)
	assert_almost_eq(stats.get_healing_per_battle(&"a"), 20.0, 0.001)
	assert_eq(stats.get_healing_per_battle(&"b"), 0.0)
	assert_string_contains(stats.report(), "Heal/btl")


func test_level_lead_win_rate() -> void:
	var stats := BalanceStats.new()
	stats.record_level_lead(0, 0)
	stats.record_level_lead(0, 1)
	stats.record_level_lead(1, 1)
	stats.record_level_lead(0, BattleRules.ONGOING)
	assert_eq(stats.get_level_lead_battles(), 4)
	assert_almost_eq(stats.get_level_lead_win_rate(), 0.5, 0.001, "2 of 4 won by the team ahead")


func test_no_level_lead_means_no_rate_and_no_report_line() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	assert_eq(stats.get_level_lead_battles(), 0)
	assert_eq(stats.get_level_lead_win_rate(), 0.0)
	assert_false(stats.report().contains("Level lead"))


func test_report_names_the_level_lead() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	stats.record_level_lead(0, 0)
	assert_string_contains(stats.report(), "Level lead: the higher-level team won 1 of 1 (100.0 %)")


func test_report_names_the_iv_lead() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	assert_false(stats.report().contains("IV lead"), "no line without IV-lead battles")
	stats.iv_lead.record(0, 0)
	assert_string_contains(stats.report(), "IV lead: the team with more IVs won 1 of 1 (100.0 %)")


func test_report_names_the_health_lead_and_the_first_team() -> void:
	var stats := BalanceStats.new()
	assert_false(stats.report().contains("Health lead"))
	assert_false(stats.report().contains("First team"))
	stats.defect_lead.record(1, 1)
	stats.first_team.record(0, 1)
	assert_string_contains(stats.report(), "Health lead: the team with fewer defective genes won 1")
	assert_string_contains(stats.report(), "First team: team 0 won 0 of 1 (0.0 %)")
