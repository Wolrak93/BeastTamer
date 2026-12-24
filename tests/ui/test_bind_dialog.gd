extends GutTest
## Tests for BindDialog and BindPanel (Obtaining beasts spec §6.2).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData


func before_each() -> void:
	# No active slot: GameSession.save() writes nothing.
	GameSession.active_slot = 0
	_save = Fx.save_of(["glutschwinge"], [1])


func _wild(levels: Array) -> Array[BeastInstance]:
	var beasts: Array[BeastInstance] = []
	for level: int in levels:
		beasts.append(Fx.save_of(["dornranke"], [1], level).collection.get_beasts()[0])
		beasts.back().id = 0
	return beasts


func _open(
	beasts: Array[BeastInstance], seals: Dictionary, window := Vector2(1152, 648)
) -> BindDialog:
	_save.inventory = Inventory.new(0, seals)
	var frame := Control.new()
	frame.size = window
	add_child_autofree(frame)
	var dialog := BindDialog.new()
	frame.add_child(dialog)
	dialog.setup(_save, beasts, StatConfig.new())
	dialog.open()
	await wait_process_frames(3)
	return dialog


func test_shows_each_beast_with_the_weakest_fitting_seal() -> void:
	var dialog := await _open(_wild([10, 40]), {&"cracked": 1, &"plain": 2, &"royal": 1})
	assert_eq(dialog.get_panels().size(), 2)
	var first := dialog.get_panels()[0]
	assert_string_contains(first.get_summary().get_info(), "Level 10")
	assert_eq(first.get_picked_seal().id, &"cracked")
	assert_eq(first.get_seal_picker().item_count, 3)
	assert_string_contains(first.get_seal_picker().get_item_text(0), "Cracked Seal (1)")
	assert_eq(dialog.get_panels()[1].get_picked_seal().id, &"plain")


func test_binding_uses_the_seal_and_shows_it() -> void:
	var beasts := _wild([10])
	var dialog := await _open(beasts, {&"cracked": 1})
	var panel := dialog.get_panels()[0]
	panel.get_bind_button().pressed.emit()
	assert_same(_save.collection.find(beasts[0].id), beasts[0])
	assert_eq(_save.inventory.count_of(&"cracked"), 0)
	assert_eq(panel.get_note(), "Joined your collection")
	assert_false(panel.get_bind_button().visible)
	assert_false(panel.get_seal_picker().visible)


func test_both_beasts_can_be_bound_in_any_order() -> void:
	var beasts := _wild([10, 12])
	var dialog := await _open(beasts, {&"cracked": 2})
	dialog.get_panels()[1].get_bind_button().pressed.emit()
	assert_eq([beasts[0].id, beasts[1].id], [0, 2], "the second one only")
	dialog.get_panels()[0].get_bind_button().pressed.emit()
	assert_eq(beasts[0].id, 3)
	assert_eq(_save.inventory.count_of(&"cracked"), 0)
	dialog.close()
	dialog.open()
	for panel in dialog.get_panels():
		assert_eq(panel.get_note(), "Joined your collection")
		assert_false(panel.get_bind_button().visible)


func test_a_stronger_seal_can_be_picked() -> void:
	var dialog := await _open(_wild([10]), {&"cracked": 1, &"fine": 1})
	var panel := dialog.get_panels()[0]
	panel.get_seal_picker().select(1)
	panel.get_bind_button().pressed.emit()
	assert_eq(_save.inventory.get_seals(), {&"cracked": 1, &"fine": 0})


func test_two_beasts_share_the_last_seal() -> void:
	var dialog := await _open(_wild([10, 12]), {&"cracked": 1})
	dialog.get_panels()[0].get_bind_button().pressed.emit()
	var second := dialog.get_panels()[1]
	assert_true(second.get_bind_button().disabled)
	assert_string_contains(second.get_note(), "Cracked Seal")
	assert_eq(_save.collection.size(), 2)


func test_the_pick_stays_when_the_other_beast_is_bound() -> void:
	var dialog := await _open(_wild([10, 12]), {&"cracked": 2, &"fine": 1})
	var second := dialog.get_panels()[1]
	second.get_seal_picker().select(1)
	dialog.get_panels()[0].get_bind_button().pressed.emit()
	assert_eq(second.get_picked_seal().id, &"fine")


func test_without_a_fitting_seal_it_names_the_needed_one() -> void:
	var dialog := await _open(_wild([30, 200]), {&"cracked": 5})
	var panels := dialog.get_panels()
	assert_true(panels[0].get_bind_button().disabled)
	assert_false(panels[0].get_seal_picker().visible)
	assert_eq(panels[0].get_note(), "Needs a Plain Seal or a stronger one")
	assert_eq(panels[1].get_note(), "Needs a Royal Seal")


func test_closing_and_opening_again() -> void:
	var dialog := await _open(_wild([10]), {&"cracked": 1})
	assert_true(dialog.visible)
	dialog.get_close_button().pressed.emit()
	assert_false(dialog.visible)
	dialog.open()
	assert_true(dialog.visible)


func test_the_buttons_stay_in_the_window_even_with_many_ailments() -> void:
	for window: Vector2 in [Vector2(1152, 648), Vector2(1000, 600)]:
		for broken: bool in [false, true]:
			var beasts := _wild([100, 100])
			if broken:
				for beast in beasts:
					beast.genome = Genome.random(RandomNumberGenerator.new(), {}, 1.0)
			var dialog := await _open(beasts, {&"royal": 2}, window)
			var frame := Rect2(Vector2.ZERO, window)
			var close := dialog.get_close_button().get_global_rect()
			assert_true(frame.encloses(close), "%s %s" % [window, close])
			var scroll: ScrollContainer = (
				dialog.find_children("*", "ScrollContainer", true, false)[0]
			)
			assert_eq(scroll.get_v_scroll_bar().visible, broken)
			if broken:
				var last := dialog.get_panels()[1].get_global_rect().end.x
				var bar := scroll.get_v_scroll_bar().get_global_rect().position.x
				assert_true(last <= bar, "the bar has its own room: %s <= %s" % [last, bar])
			if not broken:
				for panel in dialog.get_panels():
					var bind := panel.get_bind_button().get_global_rect()
					assert_true(frame.encloses(bind), "%s %s" % [window, bind])
