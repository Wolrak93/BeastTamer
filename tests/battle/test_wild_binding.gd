extends GutTest
## Tests for binding after a wild battle (Obtaining beasts spec §6.2): when the dialog opens, its
## keys and the autosave.

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://battle/battle_scene.tscn")
const FOREST := preload("res://data/wild_areas/misty_forest.tres")

var _dir := ""
var _original_slots: SaveSlots
var _targets := []


func before_each() -> void:
	_dir = Fx.temp_dir("wild_binding")
	_targets = []
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir),
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.save_data = Fx.save_of(["glutschwinge", "dornranke"], [1, 2], 10)
	GameSession.save_data.inventory = Inventory.new(0, {&"cracked": 3})
	GameSession.active_slot = 1
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.wild_area = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _fight(winner: int) -> BattleScene:
	GameSession.start_wild_battle(FOREST)
	_targets.clear()
	var scene: BattleScene = SCENE.instantiate()
	add_child_autofree(scene)
	await wait_physics_frames(2)
	_end(scene, winner)
	return scene


func _end(scene: BattleScene, winner: int) -> void:
	var manager: BattleManager = scene.get_node("BattleManager")
	for actor in manager.get_actors():
		if actor.state.team != winner:
			actor.state.apply_damage(999999)
	manager.battle_ended.emit(winner)


func _bind_button(scene: BattleScene) -> Button:
	return (scene.get_node("BattleHud") as BattleHud).get_result_panel().get_bind_button()


func _dialog(scene: BattleScene) -> BindDialog:
	var found := scene.find_children("*", "BindDialog", true, false)
	return found[0] if not found.is_empty() else null


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await wait_process_frames(2)


func test_a_win_opens_the_dialog_with_every_wild_beast() -> void:
	var wild := Fx.save_of(["dornranke", "aschmotte"], [], 8).collection.get_beasts()
	for beast in wild:
		beast.id = 0
	var own := CollectionTeam.present_beasts(GameSession.save_data)
	var instinct: TrainerProfile = load(WildEncounter.INSTINCT_PATH)
	GameSession.replay(WildEncounter.to_battle_setup(FOREST, own, wild, instinct))
	var scene: BattleScene = SCENE.instantiate()
	add_child_autofree(scene)
	await wait_physics_frames(2)
	_end(scene, 0)
	assert_true(_dialog(scene).visible)
	var offered := _dialog(scene).get_panels().map(
		func(panel: BindPanel) -> BeastInstance: return panel.beast
	)
	assert_eq(offered, Array(wild))
	assert_true(_bind_button(scene).visible)


func test_a_bound_beast_is_saved() -> void:
	var scene := await _fight(0)
	var panel := _dialog(scene).get_panels()[0]
	panel.get_bind_button().pressed.emit()
	var saved := GameSession.slots.load_save(1)
	assert_eq(saved.collection.size(), 3)
	assert_eq(
		JSON.stringify(BeastSerializer.to_data(saved.collection.find(3))),
		JSON.stringify(BeastSerializer.to_data(panel.beast)),
		"genes, sex, XP, training and loadout, too"
	)
	assert_eq(saved.inventory.count_of(&"cracked"), 2)


func test_esc_closes_the_dialog_first_and_then_leaves() -> void:
	var scene := await _fight(0)
	await _press("leave_battle")
	assert_false(_dialog(scene).visible)
	assert_eq(_targets, [])
	_bind_button(scene).pressed.emit()
	assert_true(_dialog(scene).visible, "opened again")
	await _press("leave_battle")
	await _press("leave_battle")
	assert_eq(_targets, [GameSession.WILD_SCENE])


func test_enter_does_not_skip_the_dialog() -> void:
	var scene := await _fight(0)
	await _press("debug_restart")
	assert_eq(_targets, [])
	assert_true(_dialog(scene).visible)
	await _press("leave_battle")
	await _press("debug_restart")
	assert_eq(_targets, [GameSession.BATTLE_SCENE])


func test_nothing_to_bind_after_a_defeat_or_a_draw() -> void:
	for winner: int in [1, BattleRules.DRAW]:
		var scene := await _fight(winner)
		assert_null(_dialog(scene))
		assert_false(_bind_button(scene).visible)


func test_nothing_to_bind_after_a_trainer_battle() -> void:
	var scene: BattleScene = SCENE.instantiate()
	add_child_autofree(scene)
	await wait_physics_frames(2)
	_end(scene, 0)
	assert_null(_dialog(scene))
	assert_false(_bind_button(scene).visible)
