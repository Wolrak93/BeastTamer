extends GutTest
## Tests for the team select screen (Cycle 2 spec §4).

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


## A session setup with own [Glutschwinge, empty] and enemy [empty, empty].
func _half_empty_session() -> void:
	var own := TeamSetup.new()
	own.members.append(TeamMember.of(_species("glutschwinge")))
	own.members.append(null)
	var enemy := TeamSetup.new()
	enemy.members.append(null)
	enemy.members.append(null)
	enemy.trainer = load("res://data/trainers/normal.tres")
	var setup := BattleSetup.new()
	setup.teams.assign([own, enemy])
	GameSession.battle_setup = setup


func _click(button: BaseButton) -> void:
	button.pressed.emit()


func _hover_first_ability(screen: TeamSelectScreen) -> void:
	screen.get_loadout_panel().get_ability_buttons()[0].mouse_entered.emit()


## Asserts that the whole layout fits the project's window size.
func _assert_fits(screen: TeamSelectScreen, what: String) -> void:
	var window := _window_size()
	assert_eq(screen.size, window, "laid out at the window size")
	var needed := Vector2.ZERO
	for child: Control in screen.get_children():
		needed = needed.max(child.get_combined_minimum_size())
	assert_lte(needed.x, window.x, "%s: layout width" % what)
	assert_lte(needed.y, window.y, "%s: layout height" % what)


func test_it_starts_with_the_default_battle() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_slot_card(OWN, 0).get_title(), "Glutschwinge")
	assert_eq(screen.get_slot_card(ENEMY, 1).get_title(), "Funkenwerk")
	assert_true(screen.get_slot_card(OWN, 0).is_selected())
	assert_false(screen.get_fight_button().disabled, "the default battle is ready")


func test_it_restores_the_session_selection() -> void:
	_half_empty_session()
	var screen := await _spawn()
	assert_eq(screen.get_slot_card(OWN, 0).get_title(), "Glutschwinge")
	assert_eq(screen.get_slot_card(OWN, 1).get_title(), "Empty")
	assert_true(screen.get_fight_button().disabled)
	assert_eq(screen.get_problem_text(), "Fill every slot")


func test_a_roster_click_fills_the_selected_slot_and_moves_on() -> void:
	_half_empty_session()
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	_click(screen.get_roster_tile(&"felsbrecher"))
	assert_eq(screen.get_slot_card(OWN, 1).get_title(), "Felsbrecher")
	assert_true(screen.get_slot_card(ENEMY, 0).is_selected())


func test_species_in_the_selected_team_are_greyed_out() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	assert_true(screen.get_roster_tile(&"glutschwinge").disabled, "used in the own team")
	assert_eq(screen.get_roster_tile(&"glutschwinge").modulate, RosterTile.UNAVAILABLE_MODULATE)
	assert_false(screen.get_roster_tile(&"dornranke").disabled, "the selected slot's own")
	_click(screen.get_slot_card(ENEMY, 0))
	assert_false(screen.get_roster_tile(&"glutschwinge").disabled, "mirror matches are fine")
	assert_eq(screen.get_roster_tile(&"glutschwinge").modulate, Color.WHITE)


func test_random_and_dummy_only_for_enemy_slots() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 0))
	assert_true(screen.get_random_tile().disabled)
	assert_true(screen.get_dummy_tile().disabled)
	assert_eq(screen.get_random_tile().modulate, RosterTile.UNAVAILABLE_MODULATE)
	assert_eq(screen.get_dummy_tile().modulate, RosterTile.UNAVAILABLE_MODULATE)
	_click(screen.get_slot_card(ENEMY, 0))
	assert_false(screen.get_random_tile().disabled)
	assert_eq(screen.get_random_tile().modulate, Color.WHITE)
	_click(screen.get_random_tile())
	assert_eq(screen.get_slot_card(ENEMY, 0).get_title(), "Random")


func test_one_dummy_blocks_the_fight_until_every_enemy_is_one() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(ENEMY, 0))
	_click(screen.get_dummy_tile())
	assert_true(screen.get_fight_button().disabled)
	assert_string_contains(screen.get_problem_text(), "dummy")
	_click(screen.get_slot_card(ENEMY, 1))
	_click(screen.get_dummy_tile())
	assert_false(screen.get_fight_button().disabled)


func test_the_dummy_type_picker_sets_the_type() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(ENEMY, 0))
	_click(screen.get_dummy_tile())
	var picker := screen.get_slot_card(ENEMY, 0).get_type_picker()
	var rock := -1
	for i in picker.item_count:
		if picker.get_item_text(i) == "Rock":
			rock = i
	picker.select(rock)
	picker.item_selected.emit(rock)
	assert_eq(screen.get_selection().get_member(ENEMY, 0).dummy_type.id, &"rock")


func test_fight_writes_the_session_and_opens_the_battle() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	var screen := await _spawn()
	var picker := screen.get_trainer_picker()
	picker.select(2)
	picker.item_selected.emit(2)
	_click(screen.get_fight_button())
	assert_eq(targets, [GameSession.BATTLE_SCENE])
	var setup := GameSession.battle_setup
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
	assert_eq(setup.teams[1].trainer.id, &"hard")
	assert_eq(setup.teams[0].members[0].species.id, &"glutschwinge")


func test_enter_starts_the_fight() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	await _spawn()
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.pressed = true
	Input.parse_input_event(enter)
	await wait_process_frames(2)
	assert_eq(targets, [GameSession.BATTLE_SCENE], "the real Enter key")
	var release := enter.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await wait_process_frames(1)


func test_enter_does_nothing_while_the_fight_is_blocked() -> void:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	_half_empty_session()
	await _spawn()
	var enter := InputEventAction.new()
	enter.action = "start_battle"
	enter.pressed = true
	Input.parse_input_event(enter)
	await wait_process_frames(2)
	assert_eq(targets, [])


func test_loadout_clicks_change_the_own_beast() -> void:
	var screen := await _spawn()
	var buttons := screen.get_loadout_panel().get_ability_buttons()
	assert_eq(buttons.size(), 7)
	var glut := _species("glutschwinge")
	var first_equipped := glut.ability_pool.find(glut.specials[0])
	_click(buttons[first_equipped])
	assert_eq(screen.get_selection().get_member(OWN, 0).loadout.size(), 3)
	assert_string_contains(screen.get_problem_text(), "needs 4 abilities")
	_click(screen.get_loadout_panel().get_reset_button())
	assert_eq(screen.get_selection().get_member(OWN, 0).loadout, glut.specials)


## Widest case: the longest FIGHT hint while an own beast shows all its ability buttons.
func test_the_layout_fits_with_the_longest_fight_hint() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(ENEMY, 0))
	_click(screen.get_dummy_tile())
	_click(screen.get_slot_card(OWN, 0))
	assert_string_contains(screen.get_problem_text(), "dummy")
	assert_eq(screen.get_loadout_panel().get_ability_buttons().size(), 7)
	await wait_process_frames(2)
	_assert_fits(screen, "longest fight hint")


## Tallest case: the info of every pool ability of every species, against two dummies of
## the longest creature type name (the longest matchup lines).
func test_the_layout_fits_with_the_largest_ability_info() -> void:
	var screen := await _spawn()
	var chart := TypeChart.new(load(TeamSelectScreen.TYPE_CONFIG_PATH) as TypeConfig)
	var decay := (load(TeamSelectScreen.COMBAT_CONFIG_PATH) as CombatConfig).heal_decay
	var longest: CreatureTypeData = null
	for file in DirAccess.get_files_at(TeamSelectScreen.CREATURE_TYPES_DIR):
		if file.ends_with(".tres"):
			var path := TeamSelectScreen.CREATURE_TYPES_DIR.path_join(file)
			var creature_type := load(path) as CreatureTypeData
			if (
				longest == null
				or creature_type.display_name.length() > longest.display_name.length()
			):
				longest = creature_type
	var dummy := load(TeamSelectScreen.DUMMY_PATH) as BeastSpeciesData
	var opponents := [TeamMember.of(dummy), TeamMember.of(dummy)]
	for member: TeamMember in opponents:
		member.dummy_type = longest
	for species in Roster.load_species():
		for ability in species.ability_pool:
			screen.get_info_box().show_ability(
				ability, species.creature_types, opponents, chart, decay, 1.13
			)
			await wait_process_frames(2)
			_assert_fits(screen, "info for %s" % ability.display_name)


## Tallest beast info: the longest species name at the highest level.
func test_the_layout_fits_with_the_longest_beast_info() -> void:
	var screen := await _spawn()
	var longest: BeastSpeciesData = null
	for species in Roster.load_species():
		if longest == null or species.display_name.length() > longest.display_name.length():
			longest = species
	var config := load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	var stats := StatBlock.compute(longest, StatFormula.MAX_LEVEL, config)
	screen.get_info_box().show_beast(longest, stats)
	await wait_process_frames(2)
	_assert_fits(screen, "info for %s" % longest.display_name)


func test_putting_something_into_a_slot_replaces_the_ability_info() -> void:
	var screen := await _spawn()
	var info := screen.get_info_box()
	_click(screen.get_slot_card(OWN, 1))
	_hover_first_ability(screen)
	_click(screen.get_roster_tile(&"felsbrecher"))
	assert_true(info.get_text().begins_with("Felsbrecher · Level"), "roster tile")
	_click(screen.get_slot_card(ENEMY, 1))
	_hover_first_ability(screen)
	_click(screen.get_random_tile())
	assert_eq(info.get_text(), AbilityInfoBox.HINT, "random")
	_click(screen.get_slot_card(ENEMY, 0))
	_hover_first_ability(screen)
	_click(screen.get_dummy_tile())
	assert_eq(info.get_text(), AbilityInfoBox.HINT, "dummy")
	_click(screen.get_slot_card(OWN, 0))
	_hover_first_ability(screen)
	screen.get_slot_card(ENEMY, 0).dummy_type_picked.emit(
		load("res://data/creature_types/rock.tres")
	)
	assert_true(info.get_text().begins_with("Glutschwinge · Level"), "dummy type")


func test_the_trainer_picker_shows_the_restored_trainer() -> void:
	_half_empty_session()
	GameSession.battle_setup.teams[1].trainer = load("res://data/trainers/hard.tres")
	var screen := await _spawn()
	var picker := screen.get_trainer_picker()
	assert_eq(picker.get_item_text(picker.selected), "Trainer: Hard")
	assert_eq(screen.get_selection().trainer.id, &"hard")
	assert_eq(picker.focus_mode, Control.FOCUS_NONE, "Enter must not open its popup")


func test_an_unknown_session_trainer_becomes_the_default_trainer() -> void:
	_half_empty_session()
	GameSession.battle_setup.teams[1].trainer = TrainerProfile.new()
	var screen := await _spawn()
	var picker := screen.get_trainer_picker()
	var default_trainer := load(TeamSelectScreen.DEFAULT_TRAINER) as TrainerProfile
	assert_eq(picker.get_item_text(picker.selected), "Trainer: Normal")
	assert_same(screen.get_selection().trainer, default_trainer, "picker and selection agree")


func test_fight_against_two_dummies_is_a_practice_battle() -> void:
	GameSession.scene_changer = func(_path: String) -> void: pass
	var screen := await _spawn()
	for slot in 2:
		_click(screen.get_slot_card(ENEMY, slot))
		_click(screen.get_dummy_tile())
	_click(screen.get_fight_button())
	var setup := GameSession.battle_setup
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
	var beasts := []
	var lineups := setup.get_lineups(Roster.load_species())
	var config := StatConfig.new()
	for team in lineups.size():
		for combatant: Combatant in lineups[team]:
			var stats := StatBlock.compute(combatant.species, config.default_level, config)
			beasts.append(BeastState.new(combatant.species, team, stats))
	assert_true(BattleRules.is_practice(beasts))


func test_hovering_an_ability_shows_its_matchups() -> void:
	var screen := await _spawn()
	screen.get_loadout_panel().get_ability_buttons()[0].mouse_entered.emit()
	var text := screen.get_info_box().get_text()
	assert_string_contains(text, "vs Gezeitenschlund: ")
	assert_string_contains(text, "vs Funkenwerk: ")
	_click(screen.get_slot_card(ENEMY, 0))
	_hover_first_ability(screen)
	text = screen.get_info_box().get_text()
	assert_string_contains(text, "vs Glutschwinge: ", "an enemy beast against the own team")
	assert_string_contains(text, "vs Dornranke: ")
