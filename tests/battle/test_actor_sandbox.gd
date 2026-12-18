extends GutTest
## Smoke test for the actor sandbox (manual check scene for arena + actors).

const SANDBOX_SCENE := preload("res://battle/sandbox/actor_sandbox.tscn")


func test_sandbox_spawns_two_teams_of_two() -> void:
	var sandbox: Node = SANDBOX_SCENE.instantiate()
	add_child_autofree(sandbox)
	await wait_physics_frames(2)
	var actors := sandbox.find_children("*", "BeastActor", true, false)
	assert_eq(actors.size(), 4)
	var teams := {}
	for actor: BeastActor in actors:
		teams[actor.state.team] = true
	assert_eq(teams.size(), 2)
	for team: int in teams:
		assert_eq(actors.filter(func(a: BeastActor) -> bool: return a.state.team == team).size(), 2)


func test_red_team_is_led_by_a_normal_enemy_trainer() -> void:
	var sandbox: Node = SANDBOX_SCENE.instantiate()
	add_child_autofree(sandbox)
	await wait_physics_frames(2)
	var trainers := sandbox.find_children("*", "EnemyCommander", true, false)
	assert_eq(trainers.size(), 1)
	var trainer: EnemyCommander = trainers[0]
	assert_eq(trainer.get_team(), 1)
	assert_eq(trainer.get_profile().id, &"normal")


func test_battle_starts_with_a_countdown_and_locked_orders() -> void:
	var sandbox: Node = SANDBOX_SCENE.instantiate()
	add_child_autofree(sandbox)
	await wait_physics_frames(2)
	var manager: BattleManager = sandbox.find_children("*", "BattleManager", true, false)[0]
	assert_ne(manager.get_phase(), BattleManager.Phase.FIGHTING)
	var player: PlayerCommander = sandbox.find_children("*", "PlayerCommander", true, false)[0]
	assert_false(player.enabled, "no orders before the fight")
	await wait_until(
		func() -> bool: return manager.get_phase() == BattleManager.Phase.FIGHTING, 6.0
	)
	assert_true(player.enabled)


func test_ai_vs_ai_setup_has_two_trainers_and_no_player() -> void:
	var sandbox: Node = SANDBOX_SCENE.instantiate()
	sandbox.setup = load("res://data/battles/ai_vs_ai.tres")
	add_child_autofree(sandbox)
	await wait_physics_frames(2)
	assert_eq(sandbox.find_children("*", "EnemyCommander", true, false).size(), 2)
	assert_eq(sandbox.find_children("*", "PlayerCommander", true, false).size(), 0)
