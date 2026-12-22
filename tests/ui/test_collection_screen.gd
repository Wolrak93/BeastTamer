extends GutTest
## Tests for the collection screen: list, selection, navigation (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/collection/collection_screen.tscn")

var _targets := []


func before_each() -> void:
	GameSession.active_slot = 0
	_targets = []
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)
	# Ids 1–3: Glutschwinge (team), Felsbrecher (level 30), Dornranke.
	GameSession.save_data = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [1, 0])
	GameSession.save_data.collection.find(2).level = 30


func after_each() -> void:
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


func _spawn(debug_tools: bool = true) -> CollectionScreen:
	var screen: CollectionScreen = SCENE.instantiate()
	screen.show_debug_tools = debug_tools
	add_child_autofree(screen)
	await wait_process_frames(1)
	return screen


func test_the_scene_is_where_the_session_looks() -> void:
	assert_true(ResourceLoader.exists(GameSession.COLLECTION_SCENE))


func test_opens_with_the_first_beast_selected() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_list().get_shown_beasts().size(), 3)
	assert_eq(screen.get_selected_beast().id, 2, "highest level first")
	assert_eq(screen.get_detail().get_beast().id, 2)
	assert_true(screen.get_list().get_tile(2).button_pressed)


func test_a_tile_selects_its_beast() -> void:
	var screen := await _spawn()
	screen.get_list().get_tile(3).pressed.emit()
	assert_eq(screen.get_selected_beast().id, 3)
	assert_eq(screen.get_detail().get_beast().id, 3)
	assert_true(screen.get_list().get_tile(3).button_pressed)
	assert_false(screen.get_list().get_tile(2).button_pressed)


func test_team_members_cannot_be_released() -> void:
	var screen := await _spawn()
	screen.get_list().get_tile(1).pressed.emit()
	assert_true(screen.get_detail().get_release_button().disabled)


func test_back_returns_to_the_team_select() -> void:
	var screen := await _spawn()
	screen.get_back_button().pressed.emit()
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_esc_returns_to_the_team_select() -> void:
	await _spawn()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_process_frames(2)
	Input.action_release("ui_cancel")
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_debug_tools_only_when_asked() -> void:
	var with_tools := await _spawn(true)
	assert_not_null(with_tools.get_debug_panel())
	assert_eq(
		with_tools.get_debug_panel().get_gene_text(Stat.Type.HP, 0),
		DebugPanel.format_gene(with_tools.get_selected_beast().genome.get_group(&"stat_hp")[0])
	)
	var without := await _spawn(false)
	assert_null(without.get_debug_panel())


func test_without_a_session_save_it_rolls_a_starter_collection() -> void:
	GameSession.save_data = null
	var screen := await _spawn()
	assert_eq(screen.get_list().get_shown_beasts().size(), Roster.load_species().size())


func test_the_back_button_stays_on_the_screen_with_the_debug_tools() -> void:
	var screen: CollectionScreen = SCENE.instantiate()
	screen.show_debug_tools = true
	var frame := Control.new()
	frame.size = Vector2(1152, 648)
	add_child_autofree(frame)
	frame.add_child(screen)
	await wait_process_frames(2)
	assert_lte(screen.get_back_button().get_global_rect().end.y, 648.0)


func test_parents_of_an_egg_cannot_be_released() -> void:
	var child := BeastInstance.new()
	child.mother_id = 3
	GameSession.save_data.eggs.append(Egg.new(child, 0))
	var screen := await _spawn()
	assert_false(screen.get_detail().get_release_button().disabled, "beast 2 is free")
	screen.get_list().get_tile(3).pressed.emit()
	assert_true(screen.get_detail().get_release_button().disabled)
	assert_eq(screen.get_detail().get_release_note(), "Has an egg")
	screen.get_detail().release_requested.emit()
	assert_false(screen.get_confirm_dialog().visible)


func test_breeding_opens_the_breeding_screen() -> void:
	var screen := await _spawn()
	screen.get_breeding_button().pressed.emit()
	assert_eq(_targets, [GameSession.BREEDING_SCENE])


func test_the_details_name_the_parents() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_detail().get_parents_text(), "Parents: unknown")
	GameSession.save_data.collection.find(3).mother_id = 1
	GameSession.save_data.collection.find(3).father_id = 99
	screen.get_list().get_tile(3).pressed.emit()
	assert_eq(screen.get_detail().get_parents_text(), "Mother: Glutschwinge · Father: released")
