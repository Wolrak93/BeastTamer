extends GutTest
## Tests for the beast level per team on the team select screen (Combat model v2 spec §8.2).

const SCENE := preload("res://ui/team_select/team_select_screen.tscn")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY


func after_each() -> void:
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


## The screen at the project's window size (the headless viewport is much smaller).
func _spawn() -> TeamSelectScreen:
	var screen: TeamSelectScreen = SCENE.instantiate()
	# Not anchored to the (tiny) headless viewport, so it can take the window size.
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child_autofree(screen)
	screen.size = _window_size()
	await wait_process_frames(1)
	return screen


func _window_size() -> Vector2:
	return Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)


func _species(id: String) -> BeastSpeciesData:
	return load("res://data/species/%s.tres" % id) as BeastSpeciesData


func _click(button: BaseButton) -> void:
	button.pressed.emit()


func _stat_config() -> StatConfig:
	return load(BeastActor.STAT_CONFIG_PATH) as StatConfig


func test_both_teams_start_at_the_default_level() -> void:
	var screen := await _spawn()
	var default_level := _stat_config().default_level
	for team in [OWN, ENEMY]:
		assert_eq(screen.get_level_picker(team).value, float(default_level))
		assert_eq(screen.get_selection().get_level(team), default_level)


func test_the_level_picker_sets_the_team_level() -> void:
	var screen := await _spawn()
	screen.get_level_picker(ENEMY).value = 200
	assert_eq(screen.get_selection().get_level(ENEMY), 200)
	assert_eq(screen.get_selection().get_member(ENEMY, 0).level, 200)
	assert_eq(screen.get_selection().get_level(OWN), _stat_config().default_level)


func test_the_info_box_shows_the_selected_beast_at_its_level() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	var text := screen.get_info_box().get_text()
	assert_true(text.begins_with("Glutschwinge · Level %d" % _stat_config().default_level), text)
	screen.get_level_picker(OWN).value = 200
	assert_true(screen.get_info_box().get_text().begins_with("Glutschwinge · Level 200"))


func test_the_info_box_shows_an_enemy_beast_at_the_enemy_level() -> void:
	var screen := await _spawn()
	screen.get_level_picker(ENEMY).value = 200
	screen.get_level_picker(OWN).value = 50
	_click(screen.get_slot_card(ENEMY, 1))
	var species := screen.get_selection().get_member(ENEMY, 1).species
	var text := screen.get_info_box().get_text()
	assert_true(text.begins_with("%s · Level 200" % species.display_name), text)


func test_a_hovered_ability_shows_the_cooldown_at_the_beast_speed() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	screen.get_level_picker(OWN).value = 200
	var glut := _species("glutschwinge")
	var ability: AbilityData = glut.ability_pool[0]
	var config := _stat_config()
	var stats := StatBlock.compute(glut, 200, config)
	var cooldown := ("%.2f" % (ability.cooldown * stats.cooldown_factor)).rstrip("0").rstrip(".")
	screen.get_loadout_panel().get_ability_buttons()[0].mouse_entered.emit()
	assert_string_contains(screen.get_info_box().get_text(), "Cooldown %s s" % cooldown)


## Typing a level and pressing Enter applies it and gives the focus back, so that the next
## Enter starts the fight (every other control is FOCUS_NONE, so Enter is unhandled input).
func test_enter_after_typing_a_level_applies_it_and_the_next_enter_starts_the_fight() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	var screen := await _spawn()
	var edit := screen.get_level_picker(OWN).get_line_edit()
	edit.grab_focus()
	await wait_process_frames(1)
	edit.text = "140"
	await _press_enter()
	assert_eq(screen.get_selection().get_level(OWN), 140)
	assert_eq(targets, [], "the first Enter only submits the level")
	await _press_enter()
	assert_eq(targets, [GameSession.BATTLE_SCENE], "the second Enter starts the fight")


func _press_enter() -> void:
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.keycode = KEY_ENTER
	enter.pressed = true
	Input.parse_input_event(enter)
	await wait_process_frames(2)
	var release := enter.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await wait_process_frames(1)
