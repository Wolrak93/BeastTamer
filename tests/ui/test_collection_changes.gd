extends GutTest
## Tests for the changes made on the collection screen and their autosave (Individual beasts
## spec §6.5, §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/collection/collection_screen.tscn")

var _dir := ""
var _original_slots: SaveSlots
var _save: SaveData


func before_each() -> void:
	_dir = Fx.temp_dir("collection")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir),
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(_path: String) -> void: pass
	# Ids 1–3: Glutschwinge (team), Felsbrecher (level 30), Dornranke.
	_save = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [1, 0])
	_save.collection.find(2).level = 30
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


func _spawn() -> CollectionScreen:
	var screen: CollectionScreen = SCENE.instantiate()
	screen.show_debug_tools = true
	add_child_autofree(screen)
	await wait_process_frames(1)
	return screen


func _saved() -> SaveData:
	return GameSession.slots.load_save(1)


func _rename(screen: CollectionScreen, text: String) -> void:
	screen.get_detail().get_name_edit().text = text
	screen.get_detail().get_name_edit().text_submitted.emit(text)


func test_rename_cleans_saves_and_updates_the_tile() -> void:
	var screen := await _spawn()
	_rename(screen, "  Brocken  ")
	assert_eq(_save.collection.find(2).nickname, "Brocken")
	assert_eq(screen.get_list().get_tile(2).get_title(), "Brocken")
	assert_eq(_saved().collection.find(2).nickname, "Brocken")


func test_an_empty_name_shows_the_species() -> void:
	var screen := await _spawn()
	_rename(screen, "Brocken")
	_rename(screen, "   ")
	assert_eq(_save.collection.find(2).nickname, "")
	assert_eq(screen.get_list().get_tile(2).get_title(), "Felsbrecher")


func test_an_unchanged_name_is_not_saved() -> void:
	var screen := await _spawn()
	_rename(screen, "")
	assert_null(_saved(), "nothing changed, nothing written")


func test_a_typed_name_goes_to_its_beast_when_switching() -> void:
	var screen := await _spawn()
	var name_edit := screen.get_detail().get_name_edit()
	name_edit.grab_focus()
	await wait_process_frames(1)
	name_edit.text = "Brocken"
	screen.get_list().get_tile(3).pressed.emit()
	assert_eq(_save.collection.find(2).nickname, "Brocken", "typed for beast 2")
	assert_eq(_save.collection.find(3).nickname, "")
	assert_eq(screen.get_selected_beast().id, 3)
	assert_eq(screen.get_list().get_tile(2).get_title(), "Brocken")
	assert_true(screen.get_list().get_tile(3).button_pressed)


func test_a_new_focus_takes_the_banked_points() -> void:
	var beast := _save.collection.find(2)
	# Move two trained points to the bank, so the invariant (spec §4.2) still holds.
	beast.training[beast.focus] -= 2
	beast.banked_points = 2
	var screen := await _spawn()
	screen.get_detail().get_focus_picker().item_selected.emit(Stat.Type.REFLEX)
	assert_eq(beast.focus, Stat.Type.REFLEX)
	assert_eq(beast.training[Stat.Type.REFLEX], 2)
	assert_eq(beast.banked_points, 0)
	assert_eq(screen.get_detail().get_banked_text(), "Banked points: 0")
	assert_eq(screen.get_detail().get_stat_row(Stat.Type.REFLEX)[2], "2")
	assert_eq(_saved().collection.find(2).focus, Stat.Type.REFLEX)


func test_release_asks_first_then_removes_and_saves() -> void:
	var screen := await _spawn()
	screen.get_list().get_tile(3).pressed.emit()
	screen.get_detail().get_release_button().pressed.emit()
	assert_true(screen.get_confirm_dialog().visible)
	assert_not_null(_save.collection.find(3), "nothing happens before the confirmation")
	screen.get_confirm_dialog().confirmed.emit()
	assert_null(_save.collection.find(3))
	assert_null(screen.get_list().get_tile(3))
	assert_eq(screen.get_selected_beast().id, 2, "the first shown beast is selected")
	assert_eq(_saved().collection.size(), 2)


func test_the_generator_adds_selects_and_saves() -> void:
	var screen := await _spawn()
	var debug := screen.get_debug_panel()
	for i in debug.get_species_picker().item_count:
		if debug.get_species_picker().get_item_text(i) == "Dornranke":
			debug.get_species_picker().select(i)
	debug.get_level_picker().value = 42
	debug.get_create_button().pressed.emit()
	assert_eq(_save.collection.size(), 4)
	var created := screen.get_selected_beast()
	assert_eq(created.id, 4)
	assert_eq(created.level, 42)
	assert_eq(created.species.id, &"dornranke")
	assert_not_null(screen.get_list().get_tile(4))
	assert_eq(_saved().collection.size(), 4)


func test_leaving_while_typing_keeps_the_name() -> void:
	var screen := await _spawn()
	var name_edit := screen.get_detail().get_name_edit()
	name_edit.grab_focus()
	await wait_process_frames(1)
	name_edit.text = "Brocken"
	screen.get_back_button().pressed.emit()
	assert_eq(_save.collection.find(2).nickname, "Brocken")
	assert_eq(_saved().collection.find(2).nickname, "Brocken")


func test_leaving_for_breeding_keeps_a_typed_name() -> void:
	var screen := await _spawn()
	var name_edit := screen.get_detail().get_name_edit()
	name_edit.grab_focus()
	await wait_process_frames(1)
	name_edit.text = "Brocken"
	screen.get_breeding_button().pressed.emit()
	assert_eq(_saved().collection.find(2).nickname, "Brocken")


func test_the_debug_button_finishes_all_eggs() -> void:
	var now := int(Time.get_unix_time_from_system())
	for mother_id: int in [1, 3]:
		var child := BeastInstance.new()
		child.species = _save.collection.find(mother_id).species
		child.mother_id = mother_id
		_save.eggs.append(Egg.new(child, now))
	var screen := await _spawn()
	screen.get_debug_panel().get_finish_eggs_button().pressed.emit()
	for egg in _save.eggs:
		assert_true(egg.is_ready(now, GeneticsConfig.new()))
	assert_eq(_saved().eggs[0].laid_at, 0)


func test_a_child_shows_the_name_just_typed_for_its_mother() -> void:
	_save.collection.find(3).mother_id = 2
	var screen := await _spawn()
	var name_edit := screen.get_detail().get_name_edit()
	name_edit.grab_focus()
	await wait_process_frames(1)
	name_edit.text = "Brocken"
	screen.get_list().get_tile(3).pressed.emit()
	assert_eq(screen.get_selected_beast().id, 3)
	assert_string_contains(screen.get_detail().get_parents_text(), "Mother: Brocken")


func test_finish_eggs_without_eggs_saves_nothing() -> void:
	var screen := await _spawn()
	screen.get_debug_panel().get_finish_eggs_button().pressed.emit()
	assert_null(_saved())


func test_leaving_for_the_mage_keeps_a_typed_name() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	var screen := await _spawn()
	var name_edit := screen.get_detail().get_name_edit()
	name_edit.grab_focus()
	await wait_process_frames(1)
	name_edit.text = "Brocken"
	screen.get_mage_button().pressed.emit()
	assert_eq(_saved().collection.find(2).nickname, "Brocken")
	assert_eq(targets, [GameSession.MAGE_SCENE])


func test_debug_coins_are_added_and_saved() -> void:
	var screen := await _spawn()
	var before := GameSession.save_data.inventory.get_coins()
	screen.get_debug_panel().get_coins_button().pressed.emit()
	assert_eq(GameSession.save_data.inventory.get_coins(), before + 1000)
	assert_eq(GameSession.slots.load_save(1).inventory.get_coins(), before + 1000)
