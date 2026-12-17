extends GutTest
## Smoke test for the actor sandbox (manual check scene for arena + actors).

const SANDBOX_SCENE := preload("res://battle/sandbox/actor_sandbox.tscn")


func test_sandbox_spawns_two_teams() -> void:
	var sandbox: Node = SANDBOX_SCENE.instantiate()
	add_child_autofree(sandbox)
	await wait_physics_frames(2)
	var actors := sandbox.find_children("*", "BeastActor", true, false)
	assert_eq(actors.size(), 4)
	var teams := {}
	for actor: BeastActor in actors:
		teams[actor.state.team] = true
	assert_eq(teams.size(), 2)
