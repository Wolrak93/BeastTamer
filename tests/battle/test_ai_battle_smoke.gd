extends GutTest
## Smoke test: a whole AI-vs-AI battle with the real roster runs to its end without errors.
## Runs at 4x game speed; physics ticks are raised by the same factor, so every physics
## step still covers 1/60 s like in a normal battle.

const SANDBOX_SCENE := preload("res://battle/sandbox/actor_sandbox.tscn")
const SPEED := 4.0
## Game seconds until the test gives up (countdown + a long battle).
const TIMEOUT := 150.0

var _ticks := 60
var _max_steps := 8


func before_each() -> void:
	_ticks = Engine.physics_ticks_per_second
	_max_steps = Engine.max_physics_steps_per_frame
	Engine.physics_ticks_per_second = int(_ticks * SPEED)
	Engine.max_physics_steps_per_frame = int(_max_steps * SPEED)
	Engine.time_scale = SPEED


func after_each() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = _ticks
	Engine.max_physics_steps_per_frame = _max_steps


func test_ai_vs_ai_battle_ends_with_a_result() -> void:
	var sandbox: Node = SANDBOX_SCENE.instantiate()
	sandbox.setup = load("res://data/battles/ai_vs_ai.tres")
	add_child_autofree(sandbox)
	await wait_physics_frames(1)
	var manager: BattleManager = sandbox.find_children("*", "BattleManager", true, false)[0]
	await wait_until(
		func() -> bool: return manager.get_phase() == BattleManager.Phase.OVER, TIMEOUT
	)
	assert_eq(manager.get_phase(), BattleManager.Phase.OVER)
	assert_ne(manager.get_winner(), BattleRules.ONGOING)
	gut.p("AI vs AI: winner %d after %.1f s" % [manager.get_winner(), manager.get_fight_time()])
