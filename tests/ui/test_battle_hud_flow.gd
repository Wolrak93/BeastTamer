extends GutTest
## Tests for the battle flow parts of BattleHud: countdown and result screen.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const PLAYER_TEAM := 0

var _world: Node3D
var _hud: BattleHud


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)
	var actors := []
	for team in 2:
		var actor: BeastActor = ACTOR_SCENE.instantiate()
		actor.setup(Fx.species(), team)
		_world.add_child(actor)
		actors.append(actor)
	_hud = BattleHud.new()
	add_child_autofree(_hud)
	_hud.setup(actors)


func test_nothing_shown_at_start() -> void:
	assert_false(_hud.is_countdown_shown())
	assert_false(_hud.is_result_shown())


func test_countdown_shows_the_seconds_left() -> void:
	_hud.show_countdown(3)
	assert_true(_hud.is_countdown_shown())
	assert_eq(_hud.get_countdown_text(), "3")
	_hud.show_countdown(1)
	assert_eq(_hud.get_countdown_text(), "1")


func test_countdown_ends_with_fight_which_then_disappears() -> void:
	_hud.show_countdown(0)
	assert_eq(_hud.get_countdown_text(), "Fight!")
	await wait_seconds(BattleHud.FIGHT_TEXT_TIME + 0.3)
	assert_false(_hud.is_countdown_shown())


func test_victory_when_the_player_team_wins() -> void:
	_hud.show_result(PLAYER_TEAM, PLAYER_TEAM, 42.3)
	assert_true(_hud.is_result_shown())
	assert_eq(_hud.get_result_title(), "Victory!")


func test_defeat_when_another_team_wins() -> void:
	_hud.show_result(1, PLAYER_TEAM, 10.0)
	assert_eq(_hud.get_result_title(), "Defeat")


func test_draw() -> void:
	_hud.show_result(BattleRules.DRAW, PLAYER_TEAM, 10.0)
	assert_eq(_hud.get_result_title(), "Draw")


func test_result_shows_the_battle_time() -> void:
	_hud.show_result(PLAYER_TEAM, PLAYER_TEAM, 72.6)
	assert_string_contains(_hud.get_result_detail(), "1:12")


func test_result_hides_the_ability_bar() -> void:
	_hud.show_result(PLAYER_TEAM, PLAYER_TEAM, 10.0)
	assert_false(_hud.get_ability_bar().is_visible_in_tree())


func test_restart_button_requests_a_restart() -> void:
	watch_signals(_hud)
	_hud.show_result(1, PLAYER_TEAM, 10.0)
	_hud.get_restart_button().pressed.emit()
	assert_signal_emitted(_hud, "restart_requested")


func test_ai_vs_ai_result_names_the_winning_team() -> void:
	_hud.show_result(1, -1, 10.0)
	assert_eq(_hud.get_result_title(), "Red wins!")


func test_team_select_button_requests_the_team_select() -> void:
	watch_signals(_hud)
	_hud.show_result(1, PLAYER_TEAM, 10.0)
	_hud.get_team_select_button().pressed.emit()
	assert_signal_emitted(_hud, "team_select_requested")
	assert_string_contains(_hud.get_team_select_button().text, "Team select")
