extends GutTest
## Tests for battles against wild beasts (Obtaining beasts spec §3.3): start, rewards, new
## encounter and the way back.

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://battle/battle_scene.tscn")
const FOREST := preload("res://data/wild_areas/misty_forest.tres")

var _dir := ""
var _original_slots: SaveSlots
var _targets := []


func before_each() -> void:
	_dir = Fx.temp_dir("wild_battle")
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
	GameSession.save_data = Fx.save_of(["glutschwinge", "dornranke"], [1, 2], 10)
	GameSession.active_slot = 1


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.wild_area = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _spawn() -> BattleScene:
	var scene: BattleScene = SCENE.instantiate()
	add_child_autofree(scene)
	await wait_physics_frames(2)
	return scene


func _hud(scene: BattleScene) -> BattleHud:
	return scene.get_node("BattleHud")


func _win(scene: BattleScene) -> void:
	var manager: BattleManager = scene.get_node("BattleManager")
	for actor in manager.get_actors():
		if actor.state.team == 1:
			actor.state.apply_damage(999999)
	manager.battle_ended.emit(0)


func _wild_beasts(setup: BattleSetup) -> Array:
	return setup.teams[1].members.map(
		func(member: TeamMember) -> BeastInstance: return member.beast
	)


func test_a_wild_battle_fights_the_rolled_beasts() -> void:
	assert_true(GameSession.start_wild_battle(FOREST))
	assert_eq(_targets, [GameSession.BATTLE_SCENE])
	assert_same(GameSession.wild_area, FOREST)
	var rolled := GameSession.replay_setup
	var scene := await _spawn()
	var manager: BattleManager = scene.get_node("BattleManager")
	var wild := manager.get_actors().filter(func(a: BeastActor) -> bool: return a.state.team == 1)
	assert_eq(wild.size(), rolled.teams[1].members.size())
	assert_eq(wild[0].state.species.id, _wild_beasts(rolled)[0].species.id)
	assert_eq(wild[0].state.stats.level, _wild_beasts(rolled)[0].level)
	await wait_process_frames(1)
	assert_string_contains(
		(scene.get_node("HelpOverlay/StatusLabel") as Label).text, "Misty Forest"
	)


func test_the_trainer_battle_setup_stays() -> void:
	var trainer_battle := BattleSetup.new()
	GameSession.battle_setup = trainer_battle
	GameSession.start_wild_battle(FOREST)
	assert_same(GameSession.battle_setup, trainer_battle)


func test_no_wild_battle_without_a_team_or_a_save() -> void:
	GameSession.save_data.team.assign([0, 0])
	assert_false(GameSession.start_wild_battle(FOREST))
	GameSession.save_data = null
	assert_false(GameSession.start_wild_battle(FOREST))
	assert_eq(_targets, [])


func test_a_team_with_an_empty_slot_meets_one_beast() -> void:
	GameSession.save_data.team.assign([0, 2])
	for i in 10:
		assert_true(GameSession.start_wild_battle(FOREST))
		var teams := GameSession.replay_setup.teams
		assert_eq(teams[0].members.size(), 1)
		assert_same(teams[0].members[0].beast, GameSession.save_data.collection.find(2))
		assert_eq(teams[1].members.size(), 1)


func test_a_win_gives_xp_but_no_coins() -> void:
	var beast := GameSession.save_data.collection.find(1)
	var before := beast.xp
	GameSession.start_wild_battle(FOREST)
	var scene := await _spawn()
	_win(scene)
	assert_gt(beast.xp, before)
	assert_eq(GameSession.save_data.inventory.get_coins(), 0)
	assert_false(_hud(scene).get_result_panel().get_reward_text().contains("coins"))
	assert_eq(GameSession.save_data.collection.size(), 2, "nobody joins by itself")


func test_restart_meets_new_beasts() -> void:
	GameSession.start_wild_battle(FOREST)
	var first := _wild_beasts(GameSession.replay_setup)
	var scene := await _spawn()
	var button := _hud(scene).get_restart_button()
	assert_string_contains(button.text, "New encounter")
	button.pressed.emit()
	assert_eq(_targets, [GameSession.BATTLE_SCENE, GameSession.BATTLE_SCENE])
	for beast: BeastInstance in _wild_beasts(GameSession.replay_setup):
		assert_false(first.has(beast))


func test_leaving_returns_to_the_wild_areas() -> void:
	GameSession.start_wild_battle(FOREST)
	var scene := await _spawn()
	var button := _hud(scene).get_team_select_button()
	assert_string_contains(button.text, "Wild areas")
	button.pressed.emit()
	assert_eq(_targets.back(), GameSession.WILD_SCENE)
	assert_same(GameSession.wild_area, FOREST, "the area stays picked")


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await wait_process_frames(2)


func test_enter_meets_new_beasts() -> void:
	GameSession.start_wild_battle(FOREST)
	var first := _wild_beasts(GameSession.replay_setup)
	await _spawn()
	await _press("debug_restart")
	assert_eq(_targets, [GameSession.BATTLE_SCENE, GameSession.BATTLE_SCENE])
	for beast: BeastInstance in _wild_beasts(GameSession.replay_setup):
		assert_false(first.has(beast))


func test_esc_returns_to_the_wild_areas() -> void:
	GameSession.start_wild_battle(FOREST)
	await _spawn()
	await _press("leave_battle")
	assert_eq(_targets, [GameSession.BATTLE_SCENE, GameSession.WILD_SCENE])


func test_closing_the_save_forgets_the_area() -> void:
	GameSession.wild_area = FOREST
	GameSession.go_to_save_select()
	assert_null(GameSession.wild_area)
