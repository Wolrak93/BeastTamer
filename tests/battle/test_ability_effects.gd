extends GutTest
## Tests for the Cycle 2 effects in battle (spec §5): heals and knockback, ordered through
## BeastAIController with the brains switched off.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const D = DamageType.Type
const Shape = AbilityData.Shape
const Effect = AbilityData.Effect

var _arena: Arena
var _controller: BeastAIController


func before_each() -> void:
	_arena = ARENA_SCENE.instantiate()
	add_child_autofree(_arena)
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_controller.autonomous = false
	_arena.add_child(_controller)
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)


func _spawn(team: int, at: Vector3, specials: Array = []) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	var species := Fx.species()
	species.specials.assign(specials)
	actor.setup(species, team)
	_arena.add_child(actor)
	actor.global_position = at
	_controller.register(actor, 7 + team)
	return actor


func _heal(shape: Shape, magnitude: float, area: float = 0.0, wind_up: float = 0.0) -> AbilityData:
	var a := Fx.ability(&"mend", [], 0.0, 10.0)
	a.shape = shape
	a.reach = 0.0
	a.area_size = area
	a.wind_up = wind_up
	a.effect = Effect.HEAL
	a.effect_magnitude = magnitude
	return a


func test_self_heal_restores_the_caster() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.SELF, 0.25)])
	a.state.apply_damage(50)
	watch_signals(_controller)
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(3)
	assert_eq(a.state.hp, 75.0)
	assert_signal_emitted_with_parameters(_controller, "healed", [a, a, 25])


func test_area_heal_reaches_only_allies_in_the_area() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.CIRCLE, 0.2, 4.0)])
	var near := _spawn(0, Vector3(2, 0, 0))
	var far := _spawn(0, Vector3(8, 0, 0))
	var enemy := _spawn(1, Vector3(-2, 0, 0))
	for actor in [a, near, far, enemy]:
		(actor as BeastActor).state.apply_damage(50)
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(3)
	assert_eq(a.state.hp, 70.0)
	assert_eq(near.state.hp, 70.0)
	assert_eq(far.state.hp, 50.0, "outside the area")
	assert_eq(enemy.state.hp, 50.0, "heals never reach enemies")
	assert_eq(a.state.heals_cast, 1)


func test_heal_wind_up_is_no_dodgeable_threat() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.CIRCLE, 0.2, 4.0, 0.5)])
	assert_true(_controller.order_ability(a, 0))
	await wait_seconds(0.2)
	assert_true(_controller.is_casting(a))
	assert_eq(_controller.threats.size(), 0, "enemies must not dodge a heal")


func _knockback(distance: float = 3.0) -> AbilityData:
	var a := Fx.ability(&"shove", [D.BLUDGEONING], 5.0, 10.0)
	a.reach = 2.5
	a.effect = Effect.KNOCKBACK
	a.effect_magnitude = distance
	return a


func test_knockback_pushes_the_target_away() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback(3.0)])
	var b := _spawn(1, Vector3(0, 0, -1))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.6)
	assert_lt(b.global_position.z, -3.5, "pushed about 3 m away from the caster")


func test_knockback_interrupts_a_wind_up() -> void:
	var blast := Fx.ability(&"blast", [D.FIRE], 10.0, 10.0)
	blast.shape = Shape.CIRCLE
	blast.reach = 0.0
	blast.area_size = 3.0
	blast.wind_up = 1.0
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback()])
	var b := _spawn(1, Vector3(0, 0, -1), [blast])
	assert_true(_controller.order_ability(b, 0))
	await wait_seconds(0.1)
	assert_true(_controller.is_casting(b))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.2)
	assert_false(_controller.is_casting(b), "the wind-up was cancelled")
	await wait_seconds(1.2)
	assert_eq(a.state.hp, a.state.max_hp, "the cancelled blast never went off")
	assert_eq(_controller.threats.size(), 0)


func test_knockback_moves_an_immobilized_target() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback(3.0)])
	var b := _spawn(1, Vector3(0, 0, -1))
	b.state.add_status(Effect.IMMOBILIZE, 10.0)
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.6)
	assert_lt(b.global_position.z, -3.5)


func test_knockback_ends_a_move_order() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback(3.0)])
	var b := _spawn(1, Vector3(0, 0, -1))
	_controller.order_move(b, Vector3(10, 0, 10))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.2)
	assert_false(_controller.has_manual_order(b), "else its brain would stay paused for good")
