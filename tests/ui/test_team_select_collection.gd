extends GutTest
## Tests for the own team from the collection on the team select screen (Individual beasts
## spec §8.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const FilledSaves = preload("res://tests/helpers/filled_saves.gd")
const SCENE := preload("res://ui/team_select/team_select_screen.tscn")
const OWN := TeamSelection.OWN
const ENEMY := TeamSelection.ENEMY

var _dir := ""
var _original_slots: SaveSlots


func before_each() -> void:
	# No active slot: GameSession.save() writes nothing unless a test opens a temp slot.
	GameSession.active_slot = 0
	# Beasts 1 and 2 are both Glutschwinge, beast 3 is a Felsbrecher; own team [1, empty].
	GameSession.save_data = Fx.save_of(["glutschwinge", "glutschwinge", "felsbrecher"], [1, 0])


func after_each() -> void:
	if _original_slots != null:
		GameSession.slots = _original_slots
		_original_slots = null
		Fx.remove_dir(_dir)
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


func _spawn() -> TeamSelectScreen:
	var screen: TeamSelectScreen = SCENE.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	return screen


func _click(button: BaseButton) -> void:
	button.pressed.emit()


func test_own_slots_show_the_beasts_enemy_slots_the_roster() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	assert_true(screen.get_beast_tile(1).is_visible_in_tree())
	assert_false(screen.get_roster_tile(&"felsbrecher").is_visible_in_tree())
	assert_false(screen.get_random_tile().is_visible_in_tree())
	_click(screen.get_slot_card(ENEMY, 0))
	assert_false(screen.get_beast_tile(1).is_visible_in_tree())
	assert_true(screen.get_roster_tile(&"felsbrecher").is_visible_in_tree())
	_click(screen.get_random_tile())
	assert_eq(screen.get_slot_card(ENEMY, 0).get_title(), "Random")


func test_a_beast_tile_fills_the_selected_slot_and_saves_the_team() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	_click(screen.get_beast_tile(3))
	assert_eq(screen.get_slot_card(OWN, 1).get_title(), "Felsbrecher")
	assert_eq(GameSession.save_data.team, [1, 3] as Array[int])


func test_beasts_in_the_team_are_greyed_out_but_not_their_species() -> void:
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	assert_true(screen.get_beast_tile(1).disabled, "in the own team")
	assert_eq(screen.get_beast_tile(1).modulate, RosterTile.UNAVAILABLE_MODULATE)
	assert_false(screen.get_beast_tile(2).disabled, "a second Glutschwinge is fine")
	_click(screen.get_beast_tile(2))
	assert_eq(GameSession.save_data.team, [1, 2] as Array[int])


func test_one_own_beast_is_enough_to_fight() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_slot_card(OWN, 1).get_title(), "Empty")
	assert_eq(screen.get_slot_card(ENEMY, 0).get_title(), "Random")
	assert_eq(screen.get_slot_card(ENEMY, 1).get_title(), "Empty", "one enemy per own beast")
	assert_false(screen.get_fight_button().disabled)


func test_an_own_slot_can_be_emptied_and_is_saved() -> void:
	GameSession.save_data = Fx.save_of(["glutschwinge", "felsbrecher"], [1, 2])
	var screen := await _spawn()
	screen.get_slot_card(OWN, 1).get_clear_button().pressed.emit()
	assert_eq(screen.get_slot_card(OWN, 1).get_title(), "Empty")
	assert_eq(GameSession.save_data.team, [1, 0] as Array[int])


func test_the_enemy_starts_at_the_own_average_level() -> void:
	GameSession.save_data = Fx.save_of(["glutschwinge", "felsbrecher"], [1, 2])
	GameSession.save_data.collection.find(2).level = 20
	var screen := await _spawn()
	assert_eq(screen.get_enemy_level_picker().value, 13.0, "(5 + 20) / 2 = 12.5")
	assert_eq(screen.get_selection().get_level(ENEMY), 13)


func test_a_restored_selection_keeps_its_enemy_level() -> void:
	var own := TeamSetup.new()
	own.members.assign([null, null])
	var enemy := TeamSetup.from_species(
		[load("res://data/species/felsbrecher.tres")], load("res://data/trainers/normal.tres")
	)
	enemy.members[0].level = 90
	var setup := BattleSetup.new()
	setup.teams.assign([own, enemy])
	GameSession.battle_setup = setup
	var screen := await _spawn()
	assert_eq(screen.get_selection().get_level(ENEMY), 90)


func test_without_a_save_the_screen_uses_an_unsaved_starter_collection() -> void:
	GameSession.save_data = null
	var screen := await _spawn()
	var first := screen.get_selection().get_member(OWN, 0)
	assert_not_null(first.beast)
	assert_eq(first.get_level(), (load(XpConfig.PATH) as XpConfig).starter_level)
	assert_not_null(screen.get_beast_tile(6), "one beast per species")
	assert_eq(screen.get_slot_card(ENEMY, 1).get_title(), "Funkenwerk", "the default battle")
	assert_null(GameSession.save_data, "nothing is saved")


func test_team_and_loadout_changes_are_written_to_the_slot() -> void:
	_dir = Fx.temp_dir("team_select")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_species(), StatConfig.new(), XpConfig.new()
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(_path: String) -> void: pass
	assert_true(FilledSaves.start_game(GameSession, 1))
	GameSession.battle_setup = null
	var screen := await _spawn()
	_click(screen.get_slot_card(OWN, 1))
	_click(screen.get_beast_tile(3))
	assert_eq(GameSession.slots.load_save(1).team, [1, 3] as Array[int], "the team is saved")
	_click(screen.get_slot_card(OWN, 0))
	var species := GameSession.save_data.collection.find(1).species
	var equipped := species.ability_pool.find(species.specials[0])
	_click(screen.get_loadout_panel().get_ability_buttons()[equipped])
	var saved := GameSession.slots.load_save(1).collection.find(1)
	assert_eq(saved.loadout, GameSession.save_data.collection.find(1).loadout, "the loadout too")
	assert_eq(saved.loadout.size(), 3)
