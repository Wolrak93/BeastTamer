extends GutTest
## Tests for the save slot side of the GameSession autoload (Individual beasts spec §6.5, §7.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const FilledSaves = preload("res://tests/helpers/filled_saves.gd")
const IRRWISCH := preload("res://data/starters/irrwisch.tres")

var _dir := ""
var _original_slots: SaveSlots
var _targets := []


func before_each() -> void:
	_dir = Fx.temp_dir("session")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_all(), StatConfig.new(), XpConfig.new()
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	_targets = []
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.new_game_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func test_the_autoload_uses_the_real_save_directory() -> void:
	assert_eq(_original_slots.store.slot_path(1), "user://saves/slot_1.json")


func test_a_new_game_opens_the_wild_areas_with_the_starter() -> void:
	GameSession.battle_setup = BattleSetup.new()
	assert_true(GameSession.choose_starter(2))
	assert_eq(GameSession.new_game_slot, 2)
	assert_eq(GameSession.slots.get_info(2).state, SlotInfo.State.EMPTY, "nothing saved yet")
	assert_true(GameSession.new_game(2, IRRWISCH, "Wisp"))
	assert_eq(GameSession.active_slot, 2)
	assert_eq(GameSession.new_game_slot, 0)
	assert_eq(GameSession.save_data.collection.size(), 1)
	assert_eq(GameSession.save_data.team, [1, 0] as Array[int], "the slots of default.tres")
	assert_null(GameSession.battle_setup, "the previous selection belonged to another save")
	assert_eq(GameSession.slots.load_save(2).collection.find(1).get_display_name(), "Wisp")
	assert_eq(_targets, [GameSession.STARTER_SCENE, GameSession.WILD_SCENE])


func test_a_slot_with_a_save_takes_no_new_game() -> void:
	FilledSaves.start_game(GameSession, 1)
	_targets.clear()
	assert_false(GameSession.choose_starter(1))
	assert_false(GameSession.new_game(1, IRRWISCH))
	assert_eq(GameSession.save_data.collection.size(), 6)
	assert_eq(_targets, [])


func test_leaving_the_choice_creates_nothing() -> void:
	GameSession.choose_starter(3)
	GameSession.cancel_new_game()
	assert_eq(GameSession.new_game_slot, 0)
	assert_eq(GameSession.slots.get_info(3).state, SlotInfo.State.EMPTY)
	assert_eq(_targets, [GameSession.STARTER_SCENE, GameSession.SAVE_SELECT_SCENE])


func test_continue_loads_the_slot() -> void:
	FilledSaves.start_game(GameSession, 3)
	GameSession.active_slot = 0
	GameSession.save_data = null
	_targets.clear()
	assert_true(GameSession.continue_game(3))
	assert_eq(GameSession.active_slot, 3)
	assert_eq(GameSession.save_data.collection.size(), 6)
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_continue_refuses_an_empty_slot() -> void:
	assert_false(GameSession.continue_game(1))
	assert_eq(GameSession.active_slot, 0)
	assert_eq(_targets, [])


func test_save_writes_the_active_slot() -> void:
	FilledSaves.start_game(GameSession, 1)
	GameSession.save_data.collection.find(1).nickname = "Ember"
	assert_true(GameSession.save())
	assert_eq(GameSession.slots.load_save(1).collection.find(1).nickname, "Ember")


func test_save_without_an_active_slot_does_nothing() -> void:
	assert_false(GameSession.save())


func test_deleting_the_active_slot_closes_it() -> void:
	FilledSaves.start_game(GameSession, 1)
	assert_eq(GameSession.delete_slot(1), OK)
	assert_eq(GameSession.active_slot, 0)
	assert_null(GameSession.save_data)
	assert_eq(GameSession.slots.get_info(1).state, SlotInfo.State.EMPTY)


func test_go_to_save_select() -> void:
	GameSession.replay_setup = BattleSetup.new()
	GameSession.go_to_save_select()
	assert_null(GameSession.replay_setup)
	assert_eq(_targets, [GameSession.SAVE_SELECT_SCENE])


func test_go_to_save_select_saves_and_closes_the_active_slot() -> void:
	FilledSaves.start_game(GameSession, 2)
	GameSession.save_data.collection.find(1).nickname = "Kept"
	GameSession.battle_setup = BattleSetup.new()
	GameSession.go_to_save_select()
	assert_eq(GameSession.active_slot, 0)
	assert_null(GameSession.save_data)
	assert_null(GameSession.battle_setup)
	assert_eq(GameSession.slots.load_save(2).collection.find(1).nickname, "Kept")


func test_continue_clears_the_previous_battle() -> void:
	FilledSaves.start_game(GameSession, 1)
	GameSession.battle_setup = BattleSetup.new()
	GameSession.replay_setup = BattleSetup.new()
	GameSession.continue_game(1)
	assert_null(GameSession.battle_setup)
	assert_null(GameSession.replay_setup)


func test_deleting_another_slot_keeps_the_active_one() -> void:
	FilledSaves.start_game(GameSession, 1)
	FilledSaves.start_game(GameSession, 2)
	assert_eq(GameSession.delete_slot(1), OK)
	assert_eq(GameSession.active_slot, 2)
	assert_not_null(GameSession.save_data)
