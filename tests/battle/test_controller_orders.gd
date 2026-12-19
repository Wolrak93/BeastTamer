extends GutTest
## Tests for orders executed by the battle: "Dodge now!" and the Commander -> controller
## adapter (ControllerOrders).

const Fx = preload("res://tests/helpers/fixtures.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const Shape = AbilityData.Shape

var _arena: Arena
var _controller: BeastAIController
var _commander: Commander


func before_each() -> void:
	_arena = ARENA_SCENE.instantiate()
	add_child_autofree(_arena)
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_controller.autonomous = false
	_arena.add_child(_controller)
	_commander = Commander.new(0, ControllerOrders.new(_controller))
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)


func _spawn(team: int, at: Vector3, specials: Array = []) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	var species := Fx.species()
	species.specials.assign(specials)
	actor.setup(species, team)
	_arena.add_child(actor)
	actor.global_position = at
	_controller.register(actor, 3 + team)
	return actor


func _wind_up_circle() -> AbilityData:
	var a := Fx.ability(&"slam", [DamageType.Type.FIRE], 10.0, 5.0)
	a.shape = Shape.CIRCLE
	a.reach = 0.0
	a.area_size = 3.0
	a.wind_up = 1.0
	return a


func test_dodge_now_dashes_away_and_grants_invulnerability() -> void:
	var a := _spawn(0, Vector3(0, 0, 0))
	_spawn(1, Vector3(0, 0, -2))
	assert_true(_controller.order_dodge(a))
	assert_true(a.is_dashing())
	assert_true(a.state.is_invulnerable())
	assert_false(a.state.cooldowns.is_ready(BeastBrain.DODGE_NOW_COOLDOWN_KEY))
	await wait_seconds(0.5)
	assert_gt(a.global_position.z, 2.0, "away from the enemy")


func test_dodge_now_has_a_cooldown() -> void:
	var a := _spawn(0, Vector3.ZERO)
	_spawn(1, Vector3(0, 0, -3))
	assert_true(_controller.order_dodge(a))
	await wait_seconds(0.5)
	assert_false(_controller.order_dodge(a))


func test_immobilized_beast_cannot_dodge_and_keeps_cooldown() -> void:
	var a := _spawn(0, Vector3.ZERO)
	_spawn(1, Vector3(0, 0, -3))
	a.state.add_status(AbilityData.Effect.IMMOBILIZE, 2.0)
	assert_false(_controller.order_dodge(a))
	assert_true(a.state.cooldowns.is_ready(BeastBrain.DODGE_NOW_COOLDOWN_KEY))


func test_dodge_now_interrupts_own_wind_up() -> void:
	var a := _spawn(0, Vector3.ZERO, [_wind_up_circle()])
	_spawn(1, Vector3(0, 0, -6))
	assert_true(_controller.order_ability(a, 0))
	await wait_seconds(0.2)
	assert_eq(_controller.threats.size(), 1)
	assert_true(_controller.order_dodge(a))
	await wait_physics_frames(2)
	assert_false(_controller.is_casting(a))
	assert_eq(_controller.threats.size(), 0)


func test_commander_stance_changes_beast() -> void:
	var a := _spawn(0, Vector3.ZERO)
	assert_true(_commander.set_stance(a.state, Fx.stance(&"reckless")))
	assert_eq(a.state.stance.id, &"reckless")


func test_commander_focus_target_sets_priority_and_ends_move_order() -> void:
	var a := _spawn(0, Vector3.ZERO)
	var b := _spawn(1, Vector3(0, 0, -5))
	_controller.order_move(a, Vector3(8, 0, 8))
	assert_true(_commander.focus_target(a.state, b.state))
	assert_eq(a.state.target_priority.mode, TargetPriority.Mode.ORDERED)
	assert_eq(a.state.target_priority.ordered[0], b.state)
	assert_false(_controller.has_manual_order(a))


func test_commander_ability_reaches_the_battle() -> void:
	var a := _spawn(0, Vector3.ZERO, [_wind_up_circle()])
	_spawn(1, Vector3(0, 0, -6))
	assert_true(_commander.use_ability(a.state, 0))
	await wait_physics_frames(2)
	assert_true(_controller.is_casting(a))


func test_commander_move_and_dodge_reach_the_battle() -> void:
	var a := _spawn(0, Vector3.ZERO)
	_spawn(1, Vector3(0, 0, -6))
	assert_true(_commander.move_to(a.state, Vector3(5, 0, 5)))
	assert_true(_controller.has_manual_order(a))
	assert_true(_commander.dodge_now(a.state))
	assert_true(a.is_dashing())


func test_commander_stance_never_reaches_a_dummy() -> void:
	var dummy: BeastActor = ACTOR_SCENE.instantiate()
	dummy.setup(Fx.dummy_species(), 0)
	_arena.add_child(dummy)
	_controller.register(dummy, 3)
	var before := dummy.state.stance
	assert_false(_commander.set_stance(dummy.state, Fx.stance(&"evasive")))
	assert_eq(dummy.state.stance, before, "the dummy keeps its stance")
