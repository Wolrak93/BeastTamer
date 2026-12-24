extends GutTest
## Tests for PairStats: win rates per pairing in battles of one beast against one.


func test_win_rate_counts_both_sides() -> void:
	var pairs := PairStats.new()
	pairs.record([[&"a"], [&"b"]], 0)
	pairs.record([[&"b"], [&"a"]], 1)
	pairs.record([[&"a"], [&"b"]], 1)
	pairs.record([[&"b"], [&"a"]], BattleRules.DRAW)
	assert_almost_eq(pairs.get_win_rate(&"a", &"b"), 0.5, 0.001)
	assert_almost_eq(pairs.get_win_rate(&"b", &"a"), 0.25, 0.001)


func test_bigger_teams_are_ignored() -> void:
	var pairs := PairStats.new()
	pairs.record([[&"a", &"b"], [&"c", &"d"]], 0)
	assert_eq(pairs.report(), "")


func test_unknown_pairs_have_no_win_rate() -> void:
	assert_eq(PairStats.new().get_win_rate(&"a", &"b"), 0.0)


func test_the_balance_report_contains_the_pairings() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	assert_string_contains(stats.report(), "Win % of the row against the column")
	assert_string_contains(stats.report(), "100.0")
