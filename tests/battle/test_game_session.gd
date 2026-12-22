extends GutTest
## Tests for the GameSession autoload: scene changes and stale replays.

const Fx = preload("res://tests/helpers/fixtures.gd")

var _targets := []


func before_each() -> void:
	_targets = []
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)


func after_each() -> void:
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


func test_team_select_drops_a_pending_replay() -> void:
	GameSession.replay_setup = BattleSetup.new()
	GameSession.go_to_team_select()
	assert_null(GameSession.replay_setup)
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_a_new_battle_drops_a_pending_replay() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(1, TrainerProfile.new())])
	GameSession.replay_setup = BattleSetup.new()
	GameSession.start_battle(setup)
	assert_null(GameSession.replay_setup)
	assert_eq(GameSession.battle_setup, setup)
	assert_eq(_targets, [GameSession.BATTLE_SCENE])


func test_collection_drops_a_pending_replay() -> void:
	GameSession.replay_setup = BattleSetup.new()
	GameSession.go_to_collection()
	assert_null(GameSession.replay_setup)
	assert_eq(_targets, [GameSession.COLLECTION_SCENE])
	assert_eq(GameSession.COLLECTION_SCENE, "res://ui/collection/collection_screen.tscn")


func test_breeding_opens_its_scene() -> void:
	GameSession.replay_setup = BattleSetup.new()
	GameSession.go_to_breeding()
	assert_null(GameSession.replay_setup)
	assert_eq(_targets, [GameSession.BREEDING_SCENE])
	assert_true(ResourceLoader.exists(GameSession.BREEDING_SCENE))
