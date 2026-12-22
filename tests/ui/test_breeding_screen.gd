extends GutTest
## Tests for BreedingScreen: pick, breed, wait, hatch, autosave, navigation (Breeding spec §9.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")
const SCENE := preload("res://ui/breeding/breeding_screen.tscn")
const START := 100000

var _dir := ""
var _original_slots: SaveSlots
var _save: SaveData
var _targets := []
var _now := START


func before_each() -> void:
	_dir = Fx.temp_dir("breeding")
	_now = START
	_targets = []
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir),
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)
	_save = Fx.save_of(
		["glutschwinge", "gezeitenschlund", "funkenwerk", "felsbrecher", "dornranke"], [1, 0]
	)
	_save.collection.find(1).sex = Sex.Type.MALE
	_save.collection.find(2).sex = Sex.Type.FEMALE
	_save.collection.find(5).sex = Sex.Type.FEMALE
	GameSession.save_data = _save
	GameSession.active_slot = 1


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _spawn(window := Vector2(1152, 648)) -> BreedingScreen:
	var screen: BreedingScreen = SCENE.instantiate()
	screen.clock = func() -> int: return _now
	var frame := Control.new()
	frame.size = window
	add_child_autofree(frame)
	frame.add_child(screen)
	await wait_process_frames(2)
	return screen


func _click(screen: BreedingScreen, id: int) -> void:
	screen.get_list().get_tile(id).pressed.emit()


func _breed(screen: BreedingScreen, first: int, second: int) -> void:
	_click(screen, first)
	_click(screen, second)
	screen.get_pair_panel().get_breed_button().pressed.emit()


func _saved() -> SaveData:
	return GameSession.slots.load_save(1)


func _press_esc() -> void:
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_process_frames(2)
	Input.action_release("ui_cancel")


func test_opens_with_all_beasts_and_no_pair() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_list().get_shown_beasts().size(), 5)
	assert_string_contains(screen.get_list().get_tile(1).get_detail(), "Male")
	assert_false(screen.get_list().get_tile(1).disabled, "team members can breed")
	assert_true(screen.get_pair_panel().get_breed_button().disabled)
	assert_true(screen.get_egg_panel().is_empty_note_visible())


func test_after_the_first_pick_beasts_that_do_not_fit_are_blocked() -> void:
	_save.collection.find(5).species = _save.collection.find(2).species
	var screen := await _spawn()
	_click(screen, 2)
	var list := screen.get_list()
	assert_true(list.get_tile(2).button_pressed)
	assert_false(list.get_tile(1).disabled)
	assert_true(list.get_tile(4).disabled)
	assert_string_ends_with(list.get_tile(4).get_detail(), "No shared group")
	assert_true(list.get_tile(5).disabled)
	assert_string_ends_with(list.get_tile(5).get_detail(), "Same sex")
	_click(screen, 2)
	assert_false(list.get_tile(4).disabled, "nothing is picked any more")
	assert_false(list.get_tile(2).button_pressed)


func test_breeding_lays_and_saves_an_egg() -> void:
	var screen := await _spawn()
	_breed(screen, 1, 2)
	assert_eq(_save.eggs.size(), 1)
	assert_eq(_save.eggs[0].laid_at, START)
	assert_eq(_saved().get_bound_ids(), [2, 1] as Array[int])
	assert_eq(screen.get_egg_panel().get_title(0), "Gezeitenschlund egg")
	assert_eq(screen.get_egg_panel().get_time_text(0), "1:00:00")
	assert_true(screen.get_pair_panel().get_breed_button().disabled, "the picks are cleared")
	for id: int in [1, 2]:
		var tile := screen.get_list().get_tile(id)
		assert_true(tile.disabled)
		assert_false(tile.button_pressed)
		assert_string_ends_with(tile.get_detail(), "Has an egg")


func test_an_egg_hatches_after_its_time() -> void:
	var screen := await _spawn()
	_breed(screen, 1, 2)
	_now += 3599
	screen.tick()
	assert_eq(screen.get_egg_panel().get_time_text(0), "0:01")
	_now += 1
	screen.tick()
	screen.get_egg_panel().get_hatch_button(0).pressed.emit()
	assert_eq(_save.eggs.size(), 0)
	assert_eq(_save.collection.size(), 6)
	assert_eq(_saved().collection.size(), 6)
	assert_not_null(screen.get_list().get_tile(6))
	assert_false(screen.get_list().get_tile(1).disabled, "the parents are free again")
	assert_true(screen.get_dialog().visible)
	assert_eq(screen.get_dialog().get_summary().get_title(), "Gezeitenschlund")
	assert_string_contains(screen.get_dialog().get_summary().get_info(), "Level 1")


func test_a_clock_set_back_restarts_the_egg() -> void:
	var screen := await _spawn()
	_breed(screen, 1, 2)
	_now -= 5000
	screen.tick()
	assert_eq(_save.eggs[0].laid_at, _now)
	assert_eq(_saved().eggs[0].laid_at, _now)


func test_swap_makes_the_other_one_the_mother() -> void:
	var screen := await _spawn()
	_click(screen, 3)
	_click(screen, 4)
	assert_eq(screen.get_pair_panel().get_child_text(), "Child: Funkenwerk")
	screen.get_pair_panel().get_swap_button().pressed.emit()
	assert_eq(screen.get_pair_panel().get_child_text(), "Child: Felsbrecher")
	screen.get_pair_panel().get_breed_button().pressed.emit()
	assert_eq(_save.eggs[0].child.species.id, &"felsbrecher")


func test_back_and_esc_return_to_the_collection() -> void:
	var screen := await _spawn()
	screen.get_back_button().pressed.emit()
	await _press_esc()
	assert_eq(_targets, [GameSession.COLLECTION_SCENE, GameSession.COLLECTION_SCENE])


func test_esc_closes_the_dialog_first() -> void:
	var screen := await _spawn()
	_breed(screen, 1, 2)
	_now += 3600
	screen.tick()
	screen.get_egg_panel().get_hatch_button(0).pressed.emit()
	await _press_esc()
	assert_false(screen.get_dialog().visible)
	assert_eq(_targets, [])


func test_without_a_session_save_it_rolls_a_starter_collection() -> void:
	GameSession.save_data = null
	var screen := await _spawn()
	assert_eq(screen.get_list().get_shown_beasts().size(), Roster.load_species().size())


func test_everything_fits_small_windows() -> void:
	for window: Vector2 in [Vector2(1152, 648), Vector2(1000, 600)]:
		var screen := await _spawn(window)
		_click(screen, 3)
		_click(screen, 4)
		await wait_process_frames(2)
		for control: Control in [
			screen.get_back_button(),
			screen.get_pair_panel().get_breed_button(),
			screen.get_pair_panel(),
			screen.get_egg_panel(),
		]:
			var end := control.get_global_rect().end
			assert_lte(end.x, window.x, "%s at %s" % [control.name, window])
			assert_lte(end.y, window.y, "%s at %s" % [control.name, window])


func test_the_dialog_fits_even_with_every_ailment() -> void:
	var beast := _save.collection.find(2)
	for stat in Stat.all():
		Genes.make_defective(beast, stat, 1)
	var screen := await _spawn(Vector2(1000, 600))
	screen.get_dialog().present(beast)
	await wait_process_frames(3)
	var close := screen.get_dialog().get_close_button().get_global_rect()
	assert_lte(close.end.y, 600.0)
	assert_gte(screen.get_dialog().get_summary().get_global_rect().position.y, 0.0)
