extends GutTest
## Tests for special abilities ordered through BeastAIController (executed by AbilityRunner).
## Brains are switched off (autonomous = false) unless a test needs them, so only the
## ordered ability causes damage.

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


func _special(
	shape: Shape, reach: float = 2.0, area: float = 0.0, wind_up: float = 0.0
) -> AbilityData:
	var a := Fx.ability(&"special", [D.FIRE], 10.0, 5.0)
	a.shape = shape
	a.reach = reach
	a.area_size = area
	a.wind_up = wind_up
	a.projectile_speed = 15.0
	return a


func _spawn(team: int, at: Vector3, specials: Array = []) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	var species := Fx.species()
	species.specials.assign(specials)
	actor.setup(species, team, Fx.stats())
	_arena.add_child(actor)
	actor.global_position = at
	_controller.register(actor, 7 + team)
	return actor


func _damaged(actor: BeastActor) -> bool:
	return actor.state.hp < actor.state.max_hp


func test_single_target_hits_after_wind_up() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_special(Shape.SINGLE, 2.5, 0.0, 0.4)])
	var b := _spawn(1, Vector3(0, 0, -1))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.2)
	assert_false(_damaged(b), "still winding up")
	assert_true(_controller.is_casting(a))
	await wait_seconds(0.4)
	assert_eq(b.state.hp, b.state.max_hp - 10)
	assert_false(a.state.cooldowns.is_ready(&"special"))


func test_order_is_rejected_on_cooldown_or_bad_slot() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_special(Shape.SINGLE)])
	var b := _spawn(1, Vector3(0, 0, -1))
	assert_false(_controller.order_ability(a, 3, b), "no such slot")
	a.state.cooldowns.start(&"special", 5.0)
	assert_false(_controller.order_ability(a, 0, b), "on cooldown")


func test_targeted_ability_needs_living_enemy_target() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_special(Shape.SINGLE)])
	var ally := _spawn(0, Vector3(2, 0, 1))
	assert_false(_controller.order_ability(a, 0, null))
	assert_false(_controller.order_ability(a, 0, ally))


func test_caster_walks_into_reach_first() -> void:
	var a := _spawn(0, Vector3(0, 0, 4), [_special(Shape.SINGLE, 2.0)])
	var b := _spawn(1, Vector3(0, 0, -4))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_until(func() -> bool: return _damaged(b), 4.0)
	assert_true(_damaged(b))


func test_circle_hits_enemies_in_area_but_not_allies() -> void:
	var a := _spawn(0, Vector3(0, 0, 6), [_special(Shape.CIRCLE, 9.0, 2.5, 0.3)])
	var ally := _spawn(0, Vector3(1.5, 0, -2))
	var b := _spawn(1, Vector3(0, 0, -2))
	var c := _spawn(1, Vector3(-1.2, 0, -3))
	var far := _spawn(1, Vector3(8, 0, -6))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.6)
	assert_true(_damaged(b))
	assert_true(_damaged(c))
	assert_false(_damaged(ally), "no friendly fire")
	assert_false(_damaged(far))


func test_telegraph_is_a_threat_during_wind_up() -> void:
	var a := _spawn(0, Vector3(0, 0, 0), [_special(Shape.CIRCLE, 0.0, 3.0, 0.8)])
	a.state.stats = Fx.stats_with_dodge_reference(77)
	_spawn(1, Vector3(8, 0, 0))
	assert_true(_controller.order_ability(a, 0))
	await wait_seconds(0.2)
	assert_eq(_controller.threats.size(), 1)
	assert_eq(_controller.threats[0].source_team, 0)
	assert_eq(_controller.threats[0].source_dodge_reference, 77, "the caster's reference")
	await wait_seconds(0.9)
	assert_eq(_controller.threats.size(), 0)


func test_cone_telegraph_carries_the_casters_dodge_reference() -> void:
	var cone := _special(Shape.CONE, 0.0, 5.0, 0.8)
	cone.cone_angle = 60.0
	var a := _spawn(0, Vector3(0, 0, 0), [cone])
	a.state.stats = Fx.stats_with_dodge_reference(77)
	var b := _spawn(1, Vector3(4, 0, 0))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.2)
	assert_eq(_controller.threats.size(), 1)
	assert_eq(_controller.threats[0].source_team, 0)
	assert_eq(_controller.threats[0].source_dodge_reference, 77, "the caster's reference")


func test_self_shield_applies_to_caster() -> void:
	var guard := _special(Shape.SELF, 0.0)
	guard.damage_types.clear()
	guard.power = 0.0
	guard.effect = Effect.SHIELD
	guard.effect_duration = 3.0
	guard.effect_magnitude = 0.5
	var a := _spawn(0, Vector3.ZERO, [guard])
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(3)
	assert_true(a.state.has_status(Effect.SHIELD))


func test_projectile_travels_and_hits() -> void:
	var a := _spawn(0, Vector3(0, 0, 4), [_special(Shape.PROJECTILE, 10.0)])
	var b := _spawn(1, Vector3(0, 0, -4))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_physics_frames(3)
	assert_false(_damaged(b), "projectile still in flight")
	await wait_until(func() -> bool: return _damaged(b), 2.0)
	assert_true(_damaged(b))


func test_dash_moves_caster_and_hits_target() -> void:
	var a := _spawn(0, Vector3(0, 0, 4), [_special(Shape.DASH, 8.0)])
	var b := _spawn(1, Vector3(0, 0, -2))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.6)
	assert_true(_damaged(b))
	assert_lt(a.global_position.z, 1.0, "dashed towards the target")


func test_caster_death_cancels_cast() -> void:
	var a := _spawn(0, Vector3(0, 0, 0), [_special(Shape.CIRCLE, 0.0, 3.0, 0.8)])
	var b := _spawn(1, Vector3(1.5, 0, 0))
	assert_true(_controller.order_ability(a, 0))
	await wait_seconds(0.2)
	a.state.apply_damage(9999)
	await wait_seconds(0.9)
	assert_false(_damaged(b))
	assert_eq(_controller.threats.size(), 0)


func test_hit_signal_reports_the_ability() -> void:
	var special := _special(Shape.SINGLE, 2.5)
	var a := _spawn(0, Vector3(0, 0, 1), [special])
	var b := _spawn(1, Vector3(0, 0, -1))
	watch_signals(_controller)
	_controller.order_ability(a, 0, b)
	await wait_seconds(0.3)
	assert_signal_emitted(_controller, "hit")
	assert_eq(get_signal_parameters(_controller, "hit")[3], special)


func test_reflexive_beast_dodges_telegraph_without_damage() -> void:
	_controller.autonomous = true
	var a := _spawn(0, Vector3(0, 0, 6), [_special(Shape.CIRCLE, 12.0, 2.5, 1.0)])
	var b := _spawn(1, Vector3(0, 0, -4))
	b.state.stats = Fx.stats(100, 10, 10, 1.0, {Stat.Type.REFLEX: 1000000})
	b.state.set_stance(Fx.stance(&"evasive"))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(1.3)
	assert_eq(b.state.hp, b.state.max_hp, "dodged out of the area")
