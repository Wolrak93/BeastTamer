extends GutTest
## Flow tests: team select → battle → Esc → team select with the selection kept.

const SCREEN := preload("res://ui/team_select/team_select_screen.tscn")
const BATTLE := preload("res://battle/battle_scene.tscn")
const Fx = preload("res://tests/helpers/fixtures.gd")

var _targets := []


func before_each() -> void:
	# No active slot: GameSession.save() writes nothing.
	GameSession.active_slot = 0
	_targets = []
	GameSession.save_data = Fx.save_of(["glutschwinge", "dornranke", "felsbrecher"], [1, 2])
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)


func after_each() -> void:
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


func test_the_save_select_screen_is_the_main_scene() -> void:
	assert_eq(GameSession.TEAM_SELECT_SCENE, "res://ui/team_select/team_select_screen.tscn")
	assert_eq(GameSession.SAVE_SELECT_SCENE, "res://ui/save_select/save_select_screen.tscn")
	assert_eq(
		ProjectSettings.get_setting("application/run/main_scene"), GameSession.SAVE_SELECT_SCENE
	)


func test_change_save_opens_the_save_select() -> void:
	var screen: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.get_change_save_button().pressed.emit()
	assert_eq(_targets, [GameSession.SAVE_SELECT_SCENE])


func test_esc_from_battle_returns_to_the_last_selection() -> void:
	var screen: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.get_slot_card(TeamSelection.OWN, 1).pressed.emit()
	screen.get_beast_tile(3).pressed.emit()
	screen.get_fight_button().pressed.emit()
	assert_eq(_targets, [GameSession.BATTLE_SCENE])
	screen.queue_free()

	var battle: BattleScene = BATTLE.instantiate()
	add_child_autofree(battle)
	await wait_physics_frames(2)
	var names := battle.find_children("*", "BeastActor", true, false).map(
		func(a: BeastActor) -> StringName: return a.state.species.id
	)
	assert_has(names, &"felsbrecher", "the battle fights the selection")
	var esc := InputEventAction.new()
	esc.action = "leave_battle"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_process_frames(2)
	assert_eq(_targets, [GameSession.BATTLE_SCENE, GameSession.TEAM_SELECT_SCENE])
	battle.queue_free()

	var again: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(again)
	await wait_process_frames(1)
	assert_eq(again.get_slot_card(TeamSelection.OWN, 1).get_title(), "Felsbrecher")


func test_the_collection_and_back_keeps_the_enemy_selection() -> void:
	var screen: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.get_slot_card(TeamSelection.ENEMY, 0).pressed.emit()
	screen.get_roster_tile(&"felsbrecher").pressed.emit()
	screen.get_enemy_level_picker().value = 40
	screen.get_trainer_picker().item_selected.emit(2)
	screen.get_collection_button().pressed.emit()
	assert_eq(_targets, [GameSession.COLLECTION_SCENE])
	assert_not_null(GameSession.battle_setup, "the selection waits in the session")
	screen.queue_free()

	var again: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(again)
	await wait_process_frames(1)
	assert_eq(again.get_slot_card(TeamSelection.ENEMY, 0).get_title(), "Felsbrecher")
	assert_eq(int(again.get_enemy_level_picker().value), 40)
	assert_eq(again.get_selection().trainer.resource_path, "res://data/trainers/hard.tres")
	assert_eq(again.get_slot_card(TeamSelection.OWN, 1).get_title(), "Dornranke")


func test_a_name_from_the_collection_shows_in_the_team_select() -> void:
	var screen: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.get_collection_button().pressed.emit()
	screen.queue_free()
	GameSession.save_data.collection.find(2).nickname = "Brocken"

	var again: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(again)
	await wait_process_frames(1)
	assert_eq(again.get_slot_card(TeamSelection.OWN, 1).get_title(), "Brocken")
	assert_eq(again.get_beast_tile(2).get_title(), "Brocken")


func test_the_wild_areas_keep_the_enemy_selection() -> void:
	var screen: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.get_enemy_level_picker().value = 40
	screen.get_wild_button().pressed.emit()
	assert_eq(_targets, [GameSession.WILD_SCENE])
	screen.queue_free()
	GameSession.start_wild_battle(load("res://data/wild_areas/misty_forest.tres"))
	GameSession.wild_area = null
	var again: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(again)
	await wait_process_frames(1)
	assert_eq(int(again.get_enemy_level_picker().value), 40)
