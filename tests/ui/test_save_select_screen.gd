extends GutTest
## Tests for the save select screen and its slot cards (Individual beasts spec §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")
const FilledSaves = preload("res://tests/helpers/filled_saves.gd")
const SCREEN := preload("res://ui/save_select/save_select_screen.tscn")

var _dir := ""
var _original_slots: SaveSlots
var _targets := []
var _screen: SaveSelectScreen


func before_each() -> void:
	_dir = Fx.temp_dir("save_select")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_species(), StatConfig.new(), XpConfig.new()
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


func _open() -> void:
	_screen = SCREEN.instantiate()
	add_child_autofree(_screen)
	await wait_process_frames(1)


func _write_corrupt(slot: int) -> void:
	var file := FileAccess.open(GameSession.slots.store.slot_path(slot), FileAccess.WRITE)
	file.store_string("{broken")
	file.close()


func test_three_empty_slots_offer_a_new_game() -> void:
	await _open()
	for slot in range(1, 4):
		var card := _screen.get_slot_card(slot)
		assert_true(card.get_new_game_button().visible)
		assert_false(card.get_continue_button().visible)
		assert_false(card.get_delete_button().visible)
		assert_eq(card.get_summary_text(), "Empty")


func test_new_game_opens_the_starter_choice() -> void:
	await _open()
	_screen.get_slot_card(2).get_new_game_button().pressed.emit()
	assert_eq(_targets, [GameSession.STARTER_SCENE])
	assert_eq(GameSession.new_game_slot, 2)
	assert_eq(GameSession.slots.get_info(2).state, SlotInfo.State.EMPTY)


func test_a_slot_with_a_save_offers_continue_and_delete() -> void:
	FilledSaves.start_game(GameSession, 1)
	_targets.clear()
	await _open()
	var card := _screen.get_slot_card(1)
	assert_false(card.get_new_game_button().visible)
	assert_true(card.get_continue_button().visible)
	assert_true(card.get_delete_button().visible)
	assert_string_contains(card.get_summary_text(), "6 beasts")
	assert_string_contains(card.get_summary_text(), "highest level 5")
	card.get_continue_button().pressed.emit()
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])
	assert_eq(GameSession.active_slot, 1)


func test_delete_asks_first() -> void:
	FilledSaves.start_game(GameSession, 3)
	await _open()
	_screen.get_slot_card(3).get_delete_button().pressed.emit()
	assert_eq(GameSession.slots.get_info(3).state, SlotInfo.State.OK, "not deleted yet")
	assert_string_contains(_screen.get_confirm_dialog().dialog_text, "slot 3")
	_screen.get_confirm_dialog().confirmed.emit()
	assert_eq(GameSession.slots.get_info(3).state, SlotInfo.State.EMPTY)
	assert_true(_screen.get_slot_card(3).get_new_game_button().visible, "the card is refreshed")


func test_a_corrupt_slot_offers_only_delete() -> void:
	_write_corrupt(2)
	await _open()
	var card := _screen.get_slot_card(2)
	assert_false(card.get_new_game_button().visible)
	assert_false(card.get_continue_button().visible)
	assert_true(card.get_delete_button().visible)
	assert_string_contains(card.get_summary_text(), "cannot be read")


func test_format_time_gives_date_and_minutes() -> void:
	var text := SaveSlotCard.format_time(1766234567)
	assert_eq(text.length(), 16)
	assert_eq(text[4], "-")
	assert_eq(text[10], " ")


func test_cancelling_the_delete_keeps_the_save() -> void:
	FilledSaves.start_game(GameSession, 3)
	await _open()
	_screen.get_slot_card(3).get_delete_button().pressed.emit()
	_screen.get_confirm_dialog().canceled.emit()
	_screen.get_confirm_dialog().confirmed.emit()
	assert_eq(GameSession.slots.get_info(3).state, SlotInfo.State.OK)


func test_a_failed_new_game_is_shown_and_the_card_refreshed() -> void:
	await _open()
	# The slot fills behind the screen's back, so the card still offers New game.
	_write_corrupt(1)
	_screen.get_slot_card(1).get_new_game_button().pressed.emit()
	assert_eq(_targets, [])
	assert_string_contains(_screen.get_status_text(), "Slot 1")
	assert_true(_screen.get_slot_card(1).get_delete_button().visible)
	assert_false(_screen.get_slot_card(1).get_new_game_button().visible)
