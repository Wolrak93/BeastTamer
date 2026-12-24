extends GutTest
## Tests for the beast level per team on the team select screen (Combat model v2 spec §8.2).

const SCENE := preload("res://ui/team_select/team_select_screen.tscn")
const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY


func after_each() -> void:
	GameSession.save_data = null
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


func before_each() -> void:
	# No active slot: GameSession.save() writes nothing.
	GameSession.active_slot = 0
	GameSession.save_data = Fx.save_of(["glutschwinge", "dornranke"], [1, 2], 30)


func _click(button: BaseButton) -> void:
	button.pressed.emit()


func _stat_config() -> StatConfig:
	return load(BeastActor.STAT_CONFIG_PATH) as StatConfig


## The stats the info box should show for own beast [param beast_id]: its level, IVs, training
## and ailments.
func _own_stats(beast_id: int) -> StatBlock:
	var beast := GameSession.save_data.collection.find(beast_id)
	return StatBlock.compute(
		beast.species,
		beast.level,
		_stat_config(),
		beast.get_ivs(),
		beast.training,
		beast.get_defects()
	)


func test_only_the_enemy_has_a_level_picker() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_enemy_level_picker().value, 30.0, "the own average")
	var pickers := screen.find_children("*", "SpinBox", true, false)
	assert_eq(pickers.size(), 1, "own beasts have their own levels")


func test_the_level_picker_sets_the_enemy_level() -> void:
	var screen := await _spawn()
	screen.get_enemy_level_picker().value = 200
	assert_eq(screen.get_selection().get_level(ENEMY), 200)
	assert_eq(screen.get_selection().get_member(ENEMY, 0).level, 200)
	assert_eq(screen.get_selection().get_member(OWN, 0).get_level(), 30, "own beasts keep theirs")


func test_the_info_box_shows_an_own_beast_with_its_ivs_and_training() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	var species := GameSession.save_data.collection.find(1).species
	var expected := BeastInfo.describe(species, _own_stats(1))
	assert_eq(screen.get_info_box().get_text(), expected)


func test_the_info_box_shows_an_enemy_beast_at_the_enemy_level() -> void:
	var screen := await _spawn()
	screen.get_enemy_level_picker().value = 200
	_click(screen.get_slot_card(ENEMY, 1))
	_click(screen.get_roster_tile(&"felsbrecher"))
	_click(screen.get_slot_card(ENEMY, 1))
	var species := screen.get_selection().get_member(ENEMY, 1).species
	var text := screen.get_info_box().get_text()
	assert_true(text.begins_with("%s · Level 200" % species.display_name), text)


func test_a_hovered_ability_shows_the_cooldown_at_the_beast_speed() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	var ability: AbilityData = GameSession.save_data.collection.find(1).species.ability_pool[0]
	var stats := _own_stats(1)
	var cooldown := ("%.2f" % (ability.cooldown * stats.cooldown_factor)).rstrip("0").rstrip(".")
	screen.get_loadout_panel().get_ability_buttons()[0].mouse_entered.emit()
	assert_string_contains(screen.get_info_box().get_text(), "Cooldown %s s" % cooldown)


## Typing a level and pressing Enter applies it and gives the focus back, so that the next
## Enter starts the fight (every other control is FOCUS_NONE, so Enter is unhandled input).
func test_enter_after_typing_a_level_applies_it_and_the_next_enter_starts_the_fight() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	var screen := await _spawn()
	var edit := screen.get_enemy_level_picker().get_line_edit()
	edit.grab_focus()
	await wait_process_frames(1)
	edit.text = "140"
	await _press_enter()
	assert_eq(screen.get_selection().get_level(ENEMY), 140)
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


func test_the_info_box_shows_the_stats_weakened_by_an_ailment() -> void:
	var beast := GameSession.save_data.collection.find(1)
	var healthy := _own_stats(1)
	Genes.make_defective(beast, Stat.Type.HP, 2)
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	assert_lt(_own_stats(1).get_value(Stat.Type.HP), healthy.get_value(Stat.Type.HP))
	assert_string_contains(
		screen.get_info_box().get_text(), BeastInfo.describe(beast.species, _own_stats(1))
	)
