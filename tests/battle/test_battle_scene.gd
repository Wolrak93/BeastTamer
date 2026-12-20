extends GutTest
## Tests for the battle scene: line-ups, commanders and the battle start.

const SCENE := preload("res://battle/battle_scene.tscn")
const AI_VS_AI := preload("res://data/battles/ai_vs_ai.tres")
const Fx = preload("res://tests/helpers/fixtures.gd")
const NORMAL_TRAINER := preload("res://data/trainers/normal.tres")
const FELSBRECHER := preload("res://data/species/felsbrecher.tres")


func _spawn(setup: BattleSetup = null) -> BattleScene:
	var scene: BattleScene = SCENE.instantiate()
	if setup != null:
		scene.setup = setup
	add_child_autofree(scene)
	await wait_physics_frames(2)
	return scene


func after_each() -> void:
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


func test_without_setup_it_runs_the_session_battle() -> void:
	GameSession.battle_setup = AI_VS_AI
	var scene := await _spawn()
	assert_eq(scene.find_children("*", "EnemyCommander", true, false).size(), 2)


func test_without_any_setup_it_runs_the_default_battle() -> void:
	var scene := await _spawn()
	assert_eq(scene.setup.resource_path, BattleScene.DEFAULT_SETUP)


func test_random_members_are_drawn_from_the_roster() -> void:
	var player := TeamSetup.new()
	player.members.append(TeamMember.random_pick())
	player.members.append(TeamMember.random_pick())
	var enemy := TeamSetup.from_species([FELSBRECHER], NORMAL_TRAINER)
	var scene := await _spawn(Fx.battle_setup([player, enemy]))
	var roster_ids := Fx.ids(Roster.load_species())
	var blue := scene.find_children("*", "BeastActor", true, false).filter(
		func(a: BeastActor) -> bool: return a.state.team == 0
	)
	assert_eq(blue.size(), 2)
	for actor: BeastActor in blue:
		assert_has(roster_ids, actor.state.species.id)


func test_spawns_two_teams_of_two() -> void:
	var scene := await _spawn()
	var actors := scene.find_children("*", "BeastActor", true, false)
	assert_eq(actors.size(), 4)
	var teams := {}
	for actor: BeastActor in actors:
		teams[actor.state.team] = true
	assert_eq(teams.size(), 2)
	for team: int in teams:
		assert_eq(actors.filter(func(a: BeastActor) -> bool: return a.state.team == team).size(), 2)


func test_red_team_is_led_by_a_normal_enemy_trainer() -> void:
	var scene := await _spawn()
	var trainers := scene.find_children("*", "EnemyCommander", true, false)
	assert_eq(trainers.size(), 1)
	var trainer: EnemyCommander = trainers[0]
	assert_eq(trainer.get_team(), 1)
	assert_eq(trainer.get_profile().id, &"normal")


func test_battle_starts_with_a_countdown_and_locked_orders() -> void:
	var scene := await _spawn()
	var manager: BattleManager = scene.find_children("*", "BattleManager", true, false)[0]
	assert_ne(manager.get_phase(), BattleManager.Phase.FIGHTING)
	var player: PlayerCommander = scene.find_children("*", "PlayerCommander", true, false)[0]
	assert_false(player.enabled, "no orders before the fight")
	await wait_until(
		func() -> bool: return manager.get_phase() == BattleManager.Phase.FIGHTING, 6.0
	)
	assert_true(player.enabled)


func test_ai_vs_ai_setup_has_two_trainers_and_no_player() -> void:
	var scene := await _spawn(AI_VS_AI)
	assert_eq(scene.find_children("*", "EnemyCommander", true, false).size(), 2)
	assert_eq(scene.find_children("*", "PlayerCommander", true, false).size(), 0)


func _record_scene_changes() -> Array:
	var targets := []
	GameSession.scene_changer = func(path: String) -> void: targets.append(path)
	return targets


func test_esc_leaves_for_the_team_select() -> void:
	var targets := _record_scene_changes()
	await _spawn()
	var esc := InputEventAction.new()
	esc.action = "leave_battle"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_process_frames(2)
	assert_eq(targets, [GameSession.TEAM_SELECT_SCENE])


func test_result_button_leaves_for_the_team_select() -> void:
	var targets := _record_scene_changes()
	var scene := await _spawn()
	var hud: BattleHud = scene.get_node("BattleHud")
	hud.get_team_select_button().pressed.emit()
	assert_eq(targets, [GameSession.TEAM_SELECT_SCENE])


func test_heals_show_a_number_and_a_flash() -> void:
	var scene := await _spawn()
	var controller: BeastAIController = (
		scene.find_children("*", "BeastAIController", true, false)[0]
	)
	var actor: BeastActor = scene.find_children("*", "BeastActor", true, false)[0]
	controller.healed.emit(actor, actor, 12, AbilityData.new())
	await wait_physics_frames(2)
	var texts := scene.find_children("*", "DamageNumber", true, false).map(
		func(n: DamageNumber) -> String: return n.text
	)
	assert_has(texts, "+12")
	assert_true(actor.is_status_shown(AbilityData.Effect.HEAL))


func _practice_setup() -> BattleSetup:
	var dummies := TeamSetup.new()
	dummies.members.assign([Fx.dummy_member(Fx.creature_type(&"fishy"))])
	dummies.trainer = NORMAL_TRAINER
	return Fx.battle_setup([Fx.team_setup(1), dummies])


func test_practice_battle_shows_the_damage_meter() -> void:
	var scene := await _spawn(_practice_setup())
	var hud: BattleHud = scene.find_children("*", "BattleHud", true, false)[0]
	assert_true(hud.get_damage_meter_panel().visible)
	var controller: BeastAIController = (
		scene.find_children("*", "BeastAIController", true, false)[0]
	)
	var actors: Array = controller.get_actors()
	var beast: BeastActor = actors[0]
	var dummy: BeastActor = actors[1]
	var result := DamageCalculator.Result.new()
	result.amount = 40
	result.type_multiplier = 1.0
	controller.hit.emit(beast, dummy, result, beast.state.species.basic_attack)
	controller.hit.emit(dummy, beast, result, beast.state.species.basic_attack)
	await wait_process_frames(2)
	assert_string_contains(hud.get_damage_meter_panel().get_text(), "40")
	assert_false(hud.get_damage_meter_panel().get_text().contains("80"), "only damage on dummies")
	assert_false(scene.get_node("HelpOverlay/StatusLabel").visible, "the meter takes its place")


func test_normal_battle_has_no_damage_meter() -> void:
	var scene := await _spawn()
	var hud: BattleHud = scene.find_children("*", "BattleHud", true, false)[0]
	assert_false(hud.get_damage_meter_panel().visible)
	assert_true(scene.get_node("HelpOverlay/StatusLabel").visible, "the trainer status shows")


func _team_species(scene: BattleScene, team: int) -> Array:
	var ids := []
	for actor: BeastActor in scene.find_children("*", "BeastActor", true, false):
		if actor.state.team == team:
			ids.append(actor.state.species.id)
	return ids


## User decision 2026-12-19: Restart fights the same battle again, random beasts included.
func test_restart_replays_the_drawn_random_beasts() -> void:
	var targets := _record_scene_changes()
	var player := TeamSetup.new()
	player.members.append(TeamMember.random_pick())
	player.members.append(TeamMember.random_pick())
	var enemy := TeamSetup.from_species([FELSBRECHER], NORMAL_TRAINER)
	var first := await _spawn(Fx.battle_setup([player, enemy]))
	var drawn := _team_species(first, 0)
	var hud: BattleHud = first.get_node("BattleHud")
	hud.get_restart_button().pressed.emit()
	assert_eq(targets, [GameSession.BATTLE_SCENE], "restart opens the battle scene again")
	assert_eq(Fx.ids(GameSession.replay_setup.get_lineups()[0]), drawn)
	var second := await _spawn()
	assert_eq(_team_species(second, 0), drawn, "the same beasts fight again")
	assert_null(GameSession.replay_setup, "a replay is taken once")


## More random members than playable roster species: the drawn team repeats a species, which
## the validator would reject. The replay was derived from a valid setup and is not re-checked.
func test_restart_of_a_team_larger_than_the_roster_works() -> void:
	var targets := _record_scene_changes()
	var player := TeamSetup.new()
	for i in Roster.load_species().size() + 1:
		player.members.append(TeamMember.random_pick())
	var enemy := TeamSetup.from_species([FELSBRECHER], NORMAL_TRAINER)
	var first := await _spawn(Fx.battle_setup([player, enemy]))
	var drawn := _team_species(first, 0)
	assert_eq(drawn.size(), player.members.size())
	(first.get_node("BattleHud") as BattleHud).get_restart_button().pressed.emit()
	assert_eq(targets, [GameSession.BATTLE_SCENE])
	var second := await _spawn()
	assert_eq(_team_species(second, 0), drawn, "the same beasts fight again")


func test_enter_restarts_with_the_same_beasts() -> void:
	var targets := _record_scene_changes()
	await _spawn()
	var enter := InputEventAction.new()
	enter.action = "debug_restart"
	enter.pressed = true
	Input.parse_input_event(enter)
	await wait_process_frames(2)
	assert_eq(targets, [GameSession.BATTLE_SCENE])
	assert_not_null(GameSession.replay_setup, "Enter replays via the session")


## The player's [param beast] against a Felsbrecher, with individual beasts.
func _individual_setup(beast: BeastInstance) -> BattleSetup:
	var player := TeamSetup.new()
	player.members.append(TeamMember.of_beast(beast))
	var enemy := TeamSetup.from_species([FELSBRECHER], NORMAL_TRAINER)
	var setup := Fx.battle_setup([player, enemy])
	setup.individual_beasts = true
	return setup


func _felsbrecher(level: int) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var config := load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	return BeastInstance.create(FELSBRECHER, level, rng, config, load(XpConfig.PATH) as XpConfig)


func _first_actor(scene: BattleScene, team: int) -> BeastActor:
	for actor: BeastActor in scene.find_children("*", "BeastActor", true, false):
		if actor.state.team == team:
			return actor
	return null


## Individual beasts spec §7.1: own beasts fight with their level, IVs and training.
func test_own_beasts_fight_with_their_ivs_and_training() -> void:
	var beast := _felsbrecher(40)
	var scene := await _spawn(_individual_setup(beast))
	var config := load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	var expected := StatBlock.compute(FELSBRECHER, 40, config, beast.get_ivs(), beast.training)
	var stats := _first_actor(scene, 0).state.stats
	for stat in Stat.all():
		assert_eq(stats.get_value(stat), expected.get_value(stat), str(Stat.Type.keys()[stat]))


## A restart fights the same enemy instance: same genome, same stats.
func test_restart_keeps_the_enemy_instances() -> void:
	var targets := _record_scene_changes()
	var first := await _spawn(_individual_setup(_felsbrecher(40)))
	var first_stats := _first_actor(first, 1).state.stats
	var hud: BattleHud = first.get_node("BattleHud")
	hud.get_restart_button().pressed.emit()
	assert_eq(targets, [GameSession.BATTLE_SCENE])
	assert_not_null(GameSession.replay_setup.teams[1].members[0].beast, "an enemy instance")
	var second := await _spawn()
	var second_stats := _first_actor(second, 1).state.stats
	for stat in Stat.all():
		assert_eq(second_stats.get_value(stat), first_stats.get_value(stat))


## A restart fights with the own beast as it is now (after XP, its new level), not as it was.
func test_restart_uses_the_current_own_beast() -> void:
	var targets := _record_scene_changes()
	var beast := _felsbrecher(40)
	var first := await _spawn(_individual_setup(beast))
	var hud: BattleHud = first.get_node("BattleHud")
	hud.get_restart_button().pressed.emit()
	assert_eq(targets, [GameSession.BATTLE_SCENE])
	beast.level = 60
	var second := await _spawn()
	assert_eq(_first_actor(second, 0).state.stats.level, 60)
