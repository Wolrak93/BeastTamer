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
