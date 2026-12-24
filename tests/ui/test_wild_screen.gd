extends GutTest
## Tests for WildScreen: areas, warning, team, seals, start and navigation (Obtaining beasts spec
## §6.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/wild/wild_screen.tscn")

var _targets := []
var _save: SaveData


func before_each() -> void:
	# No active slot: GameSession.save() writes nothing.
	GameSession.active_slot = 0
	_targets = []
	_use_save(10)
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)


func after_each() -> void:
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.wild_area = null
	GameSession.scene_changer = Callable()


func _use_save(level: int) -> void:
	_save = Fx.save_of(["glutschwinge", "dornranke", "felsbrecher"], [1, 2], level)
	GameSession.save_data = _save


func _spawn(window := Vector2(1152, 648)) -> WildScreen:
	var screen: WildScreen = SCENE.instantiate()
	var frame := Control.new()
	frame.size = window
	add_child_autofree(frame)
	frame.add_child(screen)
	await wait_process_frames(2)
	return screen


func test_shows_every_area_with_levels() -> void:
	var screen := await _spawn()
	assert_string_contains(screen.get_card(&"misty_forest").get_text_shown(), "Misty Forest")
	assert_string_contains(screen.get_card(&"misty_forest").get_text_shown(), "Level 20–40")
	assert_string_contains(screen.get_card(&"sunny_meadow").get_text_shown(), "Level 1–20")
	assert_string_contains(screen.get_card(&"silent_ruins").get_text_shown(), "Level 130–256")


func test_areas_above_the_team_warn_but_can_be_picked() -> void:
	var screen := await _spawn()
	assert_false(screen.get_card(&"sunny_meadow").is_warning_shown())
	assert_true(screen.get_card(&"tidal_coast").is_warning_shown(), "level 10 against 30")
	screen.get_card(&"tidal_coast").pressed.emit()
	assert_eq(screen.get_picked_area().id, &"tidal_coast")
	assert_false(screen.get_explore_button().disabled)


func test_the_fitting_area_is_picked_first() -> void:
	assert_eq((await _spawn()).get_picked_area().id, &"sunny_meadow")
	_use_save(20)
	assert_eq((await _spawn()).get_picked_area().id, &"misty_forest")
	_use_save(60)
	assert_eq((await _spawn()).get_picked_area().id, &"old_quarry")
	_use_save(1)
	assert_eq((await _spawn()).get_picked_area().id, &"sunny_meadow", "open from level 1")


func test_the_last_picked_area_comes_back() -> void:
	(await _spawn()).get_card(&"ember_peak").pressed.emit()
	assert_eq((await _spawn()).get_picked_area().id, &"ember_peak")


func test_shows_team_seals_and_coins() -> void:
	_save.collection.find(1).nickname = "Glut"
	_save.inventory = Inventory.new(250, {&"cracked": 3})
	var screen := await _spawn()
	assert_eq(screen.get_team_names(), ["Glut", "Dornranke"])
	assert_string_contains(screen.get_goods_text(), "Coins: 250")
	assert_string_contains(screen.get_goods_text(), "Cracked Seal: 3")
	assert_string_contains(screen.get_goods_text(), "Royal Seal: 0")


func test_explore_starts_a_battle_in_the_picked_area() -> void:
	var screen := await _spawn()
	screen.get_card(&"tidal_coast").pressed.emit()
	screen.get_explore_button().pressed.emit()
	assert_eq(_targets, [GameSession.BATTLE_SCENE])
	assert_eq(GameSession.replay_setup.wild_area.id, &"tidal_coast")


func test_without_a_team_nobody_can_explore() -> void:
	_save.team.assign([0, 0])
	var screen := await _spawn()
	assert_true(screen.get_explore_button().disabled)
	assert_string_contains(screen.get_problem_text(), "team select")


func test_the_mage_leads_back_here() -> void:
	(await _spawn()).get_mage_button().pressed.emit()
	GameSession.leave_mage()
	assert_eq(_targets, [GameSession.MAGE_SCENE, GameSession.WILD_SCENE])


func test_back_leads_to_the_team_select() -> void:
	(await _spawn()).get_back_button().pressed.emit()
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_everything_fits_into_the_window() -> void:
	_save.collection.find(1).nickname = "WWWWWWWWWWWWWWWW"
	for window: Vector2 in [Vector2(1152, 648), Vector2(1000, 600)]:
		var screen := await _spawn(window)
		var controls: Array[Control] = [
			screen.get_card(&"sunny_meadow"),
			screen.get_card(&"misty_forest"),
			screen.get_card(&"silent_ruins"),
			screen.get_mage_button(),
			screen.get_back_button(),
			screen.get_explore_button(),
		]
		for control in controls:
			var rect := control.get_global_rect()
			assert_true(Rect2(Vector2.ZERO, window).encloses(rect), "%s %s" % [window, rect])
		var meadow := screen.get_card(&"sunny_meadow")
		for portrait: PortraitFrame in meadow.find_children("*", "PortraitFrame", true, false):
			var inside := meadow.get_global_rect().encloses(portrait.get_global_rect())
			assert_true(inside, "%s: portrait inside the card" % window)
