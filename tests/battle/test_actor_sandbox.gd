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
