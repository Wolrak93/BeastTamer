extends GutTest
## Tests for LoadoutPanel and AbilityInfoBox (team select screen).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _panel() -> LoadoutPanel:
	var panel := LoadoutPanel.new()
	add_child_autofree(panel)
	return panel


func _own_member() -> TeamMember:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	species.display_name = "Alpha"
	var member := TeamMember.of(species)
	member.loadout.assign([species.ability_pool[2], species.ability_pool[0]])
	return member


func test_it_shows_the_pool_with_keys_in_equip_order() -> void:
	var panel := _panel()
	panel.show_member(_own_member(), true)
	var buttons := panel.get_ability_buttons()
	assert_eq(buttons.size(), 6)
	assert_true(buttons[2].text.begins_with("Q "), buttons[2].text)
	assert_true(buttons[0].text.begins_with("W "), buttons[0].text)
	assert_true(buttons[1].text.begins_with("– "), buttons[1].text)
	assert_string_contains(buttons[1].text, "Alpha 1")
	assert_eq(panel.get_title(), "Alpha: 2 / 4 abilities")
	assert_true(panel.get_reset_button().visible)


func test_clicks_and_hovers_are_reported() -> void:
	var panel := _panel()
	var member := _own_member()
	panel.show_member(member, true)
	watch_signals(panel)
	panel.get_ability_buttons()[3].pressed.emit()
	panel.get_ability_buttons()[4].mouse_entered.emit()
	panel.get_reset_button().pressed.emit()
	assert_signal_emitted_with_parameters(
		panel, "ability_toggled", [member.species.ability_pool[3]]
	)
	assert_signal_emitted_with_parameters(
		panel, "ability_hovered", [member.species.ability_pool[4]]
	)
	assert_signal_emitted(panel, "reset_requested")


func test_a_read_only_member_reports_hovers_but_not_clicks() -> void:
	var panel := _panel()
	panel.show_member(_own_member(), false)
	watch_signals(panel)
	panel.get_ability_buttons()[3].pressed.emit()
	panel.get_ability_buttons()[3].mouse_entered.emit()
	assert_signal_not_emitted(panel, "ability_toggled")
	assert_signal_emitted(panel, "ability_hovered")
	assert_false(panel.get_reset_button().visible)
	assert_eq(panel.get_title(), "Alpha: default loadout")


## A click rebuilds the panel while the clicked button still emits, so old buttons are
## queued for deletion, not freed at once; they must stay in the tree until then.
func test_showing_another_member_leaves_no_orphans() -> void:
	var panel := _panel()
	panel.show_member(_own_member(), true)
	panel.get_ability_buttons()[0].pressed.connect(
		func() -> void: panel.show_member(_own_member(), true)
	)
	panel.get_ability_buttons()[0].pressed.emit()
	assert_eq(panel.get_ability_buttons().size(), 6)
	assert_no_new_orphans()


func test_nothing_to_equip_for_empty_random_or_dummy_slots() -> void:
	var panel := _panel()
	panel.show_member(null, true)
	assert_eq(panel.get_ability_buttons().size(), 0)
	assert_eq(panel.get_title(), "Pick a beast")
	panel.show_member(TeamMember.random_pick(), false)
	assert_eq(panel.get_title(), "Random beast: default loadout")
	panel.show_member(Fx.dummy_member(Fx.creature_type()), false)
	assert_eq(panel.get_title(), "Training dummy: no abilities")


func test_info_box_shows_the_ability_and_the_matchups() -> void:
	var box := AbilityInfoBox.new()
	add_child_autofree(box)
	var ability := Fx.ability(&"jab")
	var chart := TypeChart.new(TypeConfig.new())
	box.show_ability(ability, [], [TeamMember.random_pick(), null], chart, 0.95)
	assert_string_contains(box.get_text(), AbilityInfo.describe(ability, 0.95))
	assert_string_contains(box.get_text(), "vs Random: unknown")
	assert_string_contains(box.get_text(), "vs empty slot: unknown")
	box.clear()
	assert_eq(box.get_text(), AbilityInfoBox.HINT)


## Enter or Space must not press the last clicked ability again (e.g. while FIGHT is off).
func test_ability_buttons_take_no_keyboard_focus() -> void:
	var panel := _panel()
	panel.show_member(_own_member(), true)
	for button in panel.get_ability_buttons():
		assert_eq(button.focus_mode, Control.FOCUS_NONE, button.text)


func test_only_editable_buttons_light_up_under_the_mouse() -> void:
	var panel := _panel()
	panel.show_member(_own_member(), true)
	for button in panel.get_ability_buttons():
		var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
		for state in ["hover", "pressed"]:
			var lit := button.get_theme_stylebox(state) as StyleBoxFlat
			assert_gt(lit.bg_color.v, normal.bg_color.v, "%s: %s" % [button.text, state])
	panel.show_member(_own_member(), false)
	for button in panel.get_ability_buttons():
		var normal := button.get_theme_stylebox("normal")
		assert_eq(button.get_theme_stylebox("hover"), normal, "read-only: %s" % button.text)
