extends GutTest
## Tests for MageScreen: prices, buying, autosave, the way back (Obtaining beasts spec §6.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/mage/mage_screen.tscn")

var _dir := ""
var _original_slots: SaveSlots
var _save: SaveData
var _targets := []


func before_each() -> void:
	_dir = Fx.temp_dir("mage")
	_targets = []
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_species(), StatConfig.new(), XpConfig.new()
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)
	_save = Fx.save_of(["dornranke"], [1])
	GameSession.save_data = _save
	GameSession.active_slot = 1


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _spawn(coins: int, seals: Dictionary = {}, window := Vector2(1152, 648)) -> MageScreen:
	_save.inventory = Inventory.new(coins, seals)
	var screen: MageScreen = SCENE.instantiate()
	var frame := Control.new()
	frame.size = window
	add_child_autofree(frame)
	frame.add_child(screen)
	await wait_process_frames(2)
	return screen


func test_shows_every_seal_with_level_price_and_count() -> void:
	var screen := await _spawn(120, {&"cracked": 3})
	assert_eq(screen.get_coins_text(), "Coins: 120")
	var row := screen.get_row_text(&"cracked")
	for part in ["Cracked Seal", "Binds up to level 20", "100 coins", "Owned: 3"]:
		assert_string_contains(row, part)
	assert_string_contains(screen.get_row_text(&"royal"), "Owned: 0")


func test_only_affordable_seals_can_be_bought() -> void:
	var screen := await _spawn(500)
	assert_false(screen.get_buy_button(&"cracked").disabled)
	assert_false(screen.get_buy_button(&"plain").disabled, "exactly enough")
	assert_true(screen.get_buy_button(&"fine").disabled)
	assert_true(screen.get_buy_button(&"royal").disabled)


func test_buying_takes_coins_gives_one_seal_and_saves() -> void:
	var screen := await _spawn(550)
	screen.get_buy_button(&"plain").pressed.emit()
	assert_eq(screen.get_coins_text(), "Coins: 50")
	assert_string_contains(screen.get_row_text(&"plain"), "Owned: 1")
	assert_true(screen.get_buy_button(&"cracked").disabled, "50 coins are too few now")
	var saved := GameSession.slots.load_save(1).inventory
	assert_eq(saved.get_coins(), 50)
	assert_eq(saved.count_of(&"plain"), 1)


func test_a_purchase_without_enough_coins_changes_and_saves_nothing() -> void:
	var screen := await _spawn(99)
	screen.get_buy_button(&"cracked").pressed.emit()
	assert_eq(_save.inventory.get_coins(), 99)
	assert_eq(_save.inventory.count_of(&"cracked"), 0)
	assert_null(GameSession.slots.load_save(1))


func test_back_leads_where_the_player_came_from() -> void:
	GameSession.go_to_mage()
	(await _spawn(0)).get_back_button().pressed.emit()
	GameSession.go_to_mage(GameSession.TEAM_SELECT_SCENE)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	var screen := await _spawn(0)
	screen._unhandled_input(esc)
	assert_eq(
		_targets,
		[
			GameSession.MAGE_SCENE,
			GameSession.COLLECTION_SCENE,
			GameSession.MAGE_SCENE,
			GameSession.TEAM_SELECT_SCENE,
		]
	)


func test_everything_fits_into_a_small_window() -> void:
	var window := Vector2(1000, 600)
	var screen := await _spawn(9999999, {&"royal": 12345}, window)
	for control: Control in [screen.get_buy_button(&"royal"), screen.get_back_button()]:
		var rect := control.get_global_rect()
		assert_true(Rect2(Vector2.ZERO, window).encloses(rect), str(rect))
