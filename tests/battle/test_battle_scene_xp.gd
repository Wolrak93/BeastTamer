extends GutTest
## Tests for the XP at the end of a battle (Individual beasts spec §6.5, §7.2). The battle end is
## triggered by downing a team and emitting BattleManager.battle_ended, so no test waits for the
## countdown.

const Fx = preload("res://tests/helpers/fixtures.gd")
const FilledSaves = preload("res://tests/helpers/filled_saves.gd")
const SCENE := preload("res://battle/battle_scene.tscn")
const AI_VS_AI := preload("res://data/battles/ai_vs_ai.tres")
const NORMAL_TRAINER := preload("res://data/trainers/normal.tres")
const FELSBRECHER := preload("res://data/species/felsbrecher.tres")
const GLUTSCHWINGE := preload("res://data/species/glutschwinge.tres")

var _dir := ""
var _original_slots: SaveSlots


func before_each() -> void:
	_dir = Fx.temp_dir("battle_xp")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir),
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(_path: String) -> void: pass
	FilledSaves.start_game(GameSession, 1)
	GameSession.battle_setup = null


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


## The save's beast 1 against a Felsbrecher at [param enemy_level], with individual beasts.
func _setup(enemy_level: int) -> BattleSetup:
	var player := TeamSetup.new()
	player.members.append(TeamMember.of_beast(GameSession.save_data.collection.find(1)))
	var enemy := TeamSetup.from_species([FELSBRECHER], NORMAL_TRAINER)
	enemy.members[0].level = enemy_level
	var setup := Fx.battle_setup([player, enemy])
	setup.individual_beasts = true
	return setup


func _spawn(setup: BattleSetup = null) -> BattleScene:
	var scene: BattleScene = SCENE.instantiate()
	scene.setup = setup
	add_child_autofree(scene)
	await wait_physics_frames(2)
	return scene


## Downs every beast of [param loser] and ends the battle with [param winner].
func _end(scene: BattleScene, loser: int, winner: int) -> void:
	var manager: BattleManager = scene.get_node("BattleManager")
	for actor in manager.get_actors():
		if actor.state.team == loser:
			actor.state.apply_damage(999999)
	manager.battle_ended.emit(winner)


func _hud(scene: BattleScene) -> BattleHud:
	return scene.get_node("BattleHud")


func test_a_win_gives_xp_saves_and_shows_the_rows() -> void:
	var beast := GameSession.save_data.collection.find(1)
	var before := beast.xp
	var scene := await _spawn(_setup(5))
	_end(scene, 1, 0)
	var config := load(XpConfig.PATH) as XpConfig
	var gained := XpRules.battle_xp(5, [5], true, config)
	assert_eq(beast.xp, before + gained)
	assert_gt(beast.level, 5, "a level 5 win gives level-ups")
	assert_eq(GameSession.slots.load_save(1).collection.find(1).xp, beast.xp, "saved")
	var text := _hud(scene).get_result_panel().get_reward_text()
	assert_string_contains(text, "%s  +%d XP" % [beast.get_display_name(), gained])
	assert_string_contains(text, "Level 5 → %d" % beast.level)


func test_a_loss_without_defeated_enemies_gives_nothing() -> void:
	var beast := GameSession.save_data.collection.find(1)
	var before := beast.xp
	var scene := await _spawn(_setup(5))
	_end(scene, 0, 1)
	assert_eq(beast.xp, before)
	assert_string_contains(_hud(scene).get_result_panel().get_reward_text(), "+0 XP")


func test_ai_vs_ai_gives_no_xp_rows() -> void:
	var scene := await _spawn(AI_VS_AI)
	_end(scene, 1, 0)
	assert_eq(_hud(scene).get_result_panel().get_reward_text(), "")


func test_a_draw_counts_the_defeated_enemies_without_the_bonus() -> void:
	var beast := GameSession.save_data.collection.find(1)
	var before := beast.xp
	var scene := await _spawn(_setup(5))
	for actor in (scene.get_node("BattleManager") as BattleManager).get_actors():
		actor.state.apply_damage(999999)
	_end(scene, 0, BattleRules.DRAW)
	var config := load(XpConfig.PATH) as XpConfig
	assert_eq(beast.xp, before + XpRules.battle_xp(5, [5], false, config))


func test_members_without_a_collection_beast_get_no_xp() -> void:
	var setup := _setup(5)
	setup.teams[0].members.append(TeamMember.of(GLUTSCHWINGE))
	var scene := await _spawn(setup)
	_end(scene, 1, 0)
	var text := _hud(scene).get_result_panel().get_reward_text()
	assert_eq(text.count(" XP"), 1, "only the collection beast gets a row")


func test_no_xp_without_a_loaded_save() -> void:
	var setup := _setup(5)
	GameSession.save_data = null
	var scene := await _spawn(setup)
	_end(scene, 1, 0)
	assert_eq(_hud(scene).get_result_panel().get_reward_text(), "")


## A restart after the XP fights with the beast's new level (spec §7.2).
func test_a_restart_after_the_xp_fights_at_the_new_level() -> void:
	var beast := GameSession.save_data.collection.find(1)
	var first := await _spawn(_setup(5))
	_end(first, 1, 0)
	assert_gt(beast.level, 5)
	_hud(first).get_restart_button().pressed.emit()
	var second := await _spawn()
	var manager: BattleManager = second.get_node("BattleManager")
	for actor in manager.get_actors():
		if actor.state.team == 0:
			assert_eq(actor.state.stats.level, beast.level)


func test_a_win_pays_coins_saves_and_shows_them() -> void:
	var before := GameSession.save_data.inventory.get_coins()
	var scene := await _spawn(_setup(5))
	_end(scene, 1, 0)
	assert_eq(GameSession.save_data.inventory.get_coins(), before + 50)
	assert_eq(GameSession.slots.load_save(1).inventory.get_coins(), before + 50, "saved")
	assert_string_contains(_hud(scene).get_result_panel().get_reward_text(), "+50 coins")


func test_a_loss_and_a_draw_pay_nothing() -> void:
	var before := GameSession.save_data.inventory.get_coins()
	for winner: int in [1, BattleRules.DRAW]:
		var scene := await _spawn(_setup(5))
		for actor in (scene.get_node("BattleManager") as BattleManager).get_actors():
			actor.state.apply_damage(999999)
		_end(scene, 0, winner)
		assert_false(_hud(scene).get_result_panel().get_reward_text().contains("coins"))
	assert_eq(GameSession.save_data.inventory.get_coins(), before)


func test_one_beast_can_fight_two() -> void:
	var setup := _setup(5)
	setup.teams[0].members.append(null)
	setup.teams[1].members.append(TeamMember.of(GLUTSCHWINGE))
	var scene := await _spawn(setup)
	var actors := scene.find_children("*", "BeastActor", true, false)
	var teams := actors.map(func(a: BeastActor) -> int: return a.state.team)
	assert_eq([teams.count(0), teams.count(1)], [1, 2])
