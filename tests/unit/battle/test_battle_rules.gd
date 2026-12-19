extends GutTest
## Tests for BattleRules: when a battle is over and who won.

const Fx = preload("res://tests/helpers/fixtures.gd")


func _kill(beast: BeastState) -> BeastState:
	beast.apply_damage(9999)
	return beast


func test_ongoing_while_two_teams_have_living_beasts() -> void:
	var beasts := [Fx.beast(null, 0), _kill(Fx.beast(null, 0)), Fx.beast(null, 1)]
	assert_eq(BattleRules.winner(beasts), BattleRules.ONGOING)


func test_last_team_standing_wins() -> void:
	var beasts := [Fx.beast(null, 0), _kill(Fx.beast(null, 1)), _kill(Fx.beast(null, 1))]
	assert_eq(BattleRules.winner(beasts), 0)


func test_any_team_number_can_win() -> void:
	var beasts := [_kill(Fx.beast(null, 0)), _kill(Fx.beast(null, 1)), Fx.beast(null, 2)]
	assert_eq(BattleRules.winner(beasts), 2)


func test_three_teams_with_two_alive_is_ongoing() -> void:
	var beasts := [Fx.beast(null, 0), _kill(Fx.beast(null, 1)), Fx.beast(null, 2)]
	assert_eq(BattleRules.winner(beasts), BattleRules.ONGOING)


func test_draw_when_everyone_is_down() -> void:
	var beasts := [_kill(Fx.beast(null, 0)), _kill(Fx.beast(null, 1))]
	assert_eq(BattleRules.winner(beasts), BattleRules.DRAW)


func _dummy(team: int) -> BeastState:
	return Fx.beast(Fx.dummy_species(), team)


func test_dummy_refills_instead_of_dying() -> void:
	var dummy := _dummy(1)
	assert_eq(dummy.apply_damage(30), 30)
	assert_eq(dummy.hp, dummy.max_hp - 30.0)
	assert_eq(dummy.apply_damage(9999), 9999, "a dummy takes every point of damage")
	assert_true(dummy.is_alive())
	assert_eq(dummy.hp, dummy.max_hp)


func test_dummy_refills_at_exactly_zero_hp() -> void:
	var dummy := _dummy(1)
	assert_eq(dummy.apply_damage(int(dummy.max_hp)), int(dummy.max_hp))
	assert_true(dummy.is_alive())
	assert_eq(dummy.hp, dummy.max_hp)


func test_battle_against_only_dummies_is_practice_and_never_ends() -> void:
	var beasts := [Fx.beast(null, 0), _dummy(1), _dummy(1)]
	assert_true(BattleRules.is_practice(beasts))
	assert_eq(BattleRules.winner(beasts), BattleRules.ONGOING)
	_kill(beasts[0])
	assert_eq(BattleRules.winner(beasts), BattleRules.ONGOING, "not even when the player is down")


func test_dummies_are_ignored_in_a_real_battle() -> void:
	var beasts := [Fx.beast(null, 0), Fx.beast(null, 1), _dummy(1)]
	assert_false(BattleRules.is_practice(beasts))
	_kill(beasts[1])
	assert_eq(BattleRules.winner(beasts), 0, "the dummy does not keep team 1 in the battle")
