extends GutTest
## Tests for StarterScreen (New game spec §3.2).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/new_game/starter_screen.tscn")

var _dir := ""
var _original_slots: SaveSlots
var _targets := []


func before_each() -> void:
	_dir = Fx.temp_dir("starter_screen")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_all(), StatConfig.new(), XpConfig.new()
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	_targets = []
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)
	GameSession.new_game_slot = 2


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.new_game_slot = 0
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _spawn() -> StarterScreen:
	var screen: StarterScreen = SCENE.instantiate()
	var frame := Control.new()
	frame.size = Vector2(1152, 648)
	add_child_autofree(frame)
	frame.add_child(screen)
	await wait_process_frames(2)
	return screen


func test_nothing_is_picked_at_first() -> void:
	var screen := await _spawn()
	assert_null(screen.get_picked())
	assert_true(screen.get_start_button().disabled)
	for id: StringName in [
		&"wirrauge", &"zweihornwespe", &"knisterklotz", &"zeterling", &"irrwisch"
	]:
		assert_not_null(screen.get_tile(id), str(id))


func test_picking_shows_who_beats_whom() -> void:
	var screen := await _spawn()
	screen.get_tile(&"wirrauge").pressed.emit()
	assert_eq(screen.get_picked().id, &"wirrauge")
	assert_string_contains(screen.get_tile(&"zweihornwespe").get_detail(), "Loses to Wirrauge")
	assert_string_contains(screen.get_tile(&"irrwisch").get_detail(), "Beats Wirrauge")
	assert_string_contains(screen.get_info_text(), "Strong against: Zweihornwespe, Knisterklotz")
	assert_string_contains(screen.get_info_text(), "Weak against: Zeterling, Irrwisch")
	assert_string_contains(screen.get_info_text(), "Acid Drop")
	assert_string_contains(screen.get_start_button().text, "Wirrauge")
	screen.get_tile(&"irrwisch").pressed.emit()
	assert_false(screen.get_tile(&"irrwisch").get_detail().contains("Wirrauge"), "old note gone")
	assert_string_contains(screen.get_tile(&"wirrauge").get_detail(), "Loses to Irrwisch")


func test_start_creates_the_save_with_the_nickname() -> void:
	var screen := await _spawn()
	screen.get_tile(&"zeterling").pressed.emit()
	screen.get_name_field().text = "Pip"
	screen.get_start_button().pressed.emit()
	assert_eq(_targets, [GameSession.WILD_SCENE])
	var beast := GameSession.slots.load_save(2).collection.find(1)
	assert_eq([beast.species.id, beast.nickname], [&"zeterling", "Pip"])


func test_back_and_esc_create_nothing() -> void:
	var screen := await _spawn()
	screen.get_tile(&"zeterling").pressed.emit()
	screen.get_back_button().pressed.emit()
	assert_eq(_targets, [GameSession.SAVE_SELECT_SCENE])
	GameSession.new_game_slot = 2
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	Input.parse_input_event(event)
	await wait_process_frames(2)
	assert_eq(_targets.size(), 2)
	assert_eq(GameSession.slots.get_info(2).state, SlotInfo.State.EMPTY)


func test_a_failed_save_is_shown() -> void:
	var screen := await _spawn()
	screen.get_tile(&"zeterling").pressed.emit()
	# The slot fills behind the screen's back.
	var file := FileAccess.open(GameSession.slots.store.slot_path(2), FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	screen.get_start_button().pressed.emit()
	assert_eq(_targets, [])
	assert_string_contains(screen.get_status_text(), "could not be saved")


func test_without_a_slot_nobody_can_start() -> void:
	GameSession.new_game_slot = 0
	var screen := await _spawn()
	screen.get_tile(&"zeterling").pressed.emit()
	assert_true(screen.get_start_button().disabled)


func test_everything_fits_into_the_window() -> void:
	var screen := await _spawn()
	var window := Rect2(0, 0, 1152, 648)
	for starter: BeastSpeciesData in (load(StarterCircle.PATH) as StarterCircle).species:
		screen.get_tile(starter.id).pressed.emit()
		await wait_process_frames(2)
		var controls: Array[Control] = [
			screen.get_start_button(), screen.get_back_button(), screen.get_name_field()
		]
		for other: BeastSpeciesData in (load(StarterCircle.PATH) as StarterCircle).species:
			controls.append(screen.get_tile(other.id))
		for control in controls:
			var rect := control.get_global_rect()
			assert_true(window.encloses(rect), "%s: %s" % [starter.id, rect])


func test_the_tiles_do_not_overlap() -> void:
	var screen := await _spawn()
	var species := (load(StarterCircle.PATH) as StarterCircle).species
	for i in species.size():
		for k in i:
			var one := screen.get_tile(species[i].id).get_global_rect()
			var other := screen.get_tile(species[k].id).get_global_rect()
			assert_false(one.intersects(other), "%s, %s" % [species[i].id, species[k].id])
