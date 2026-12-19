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
	actor.setup(species, team, Fx.stats())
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
	var heal := _heal(Shape.SELF, 0.25)
	var a := _spawn(0, Vector3.ZERO, [heal])
	a.state.apply_damage(50)
	watch_signals(_controller)
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(3)
	assert_eq(a.state.hp, 75.0)
	var params: Array = get_signal_parameters(_controller, "healed", 0)
	assert_eq(params.slice(0, 3), [a, a, 25])
	assert_eq((params[3] as AbilityData).id, heal.id, "the heal is named")


func test_area_heal_reaches_only_allies_in_the_area() -> void:
	var heal := _heal(Shape.CIRCLE, 0.2, 4.0)
	var a := _spawn(0, Vector3.ZERO, [heal])
	var near := _spawn(0, Vector3(2, 0, 0))
	var far := _spawn(0, Vector3(8, 0, 0))
	var enemy := _spawn(1, Vector3(-2, 0, 0))
	for actor in [a, near, far, enemy]:
		(actor as BeastActor).state.apply_damage(50)
	watch_signals(_controller)
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(3)
	assert_eq(a.state.hp, 70.0)
	assert_eq(near.state.hp, 70.0)
	assert_eq(far.state.hp, 50.0, "outside the area")
	assert_eq(enemy.state.hp, 50.0, "heals never reach enemies")
	assert_eq(a.state.heals_cast, 1)
	assert_signal_emit_count(_controller, "healed", 2)
	var first: Array = get_signal_parameters(_controller, "healed", 0)
	var second: Array = get_signal_parameters(_controller, "healed", 1)
	assert_eq(first.slice(0, 3), [a, a, 20])
	assert_eq(second.slice(0, 3), [a, near, 20])
	assert_eq(first[3], second[3], "both heals come from the same ability")
	assert_eq((first[3] as AbilityData).id, heal.id)


func test_heal_wind_up_is_no_dodgeable_threat() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.CIRCLE, 0.2, 4.0, 0.5)])
	assert_true(_controller.order_ability(a, 0))
	await wait_seconds(0.2)
	assert_true(_controller.is_casting(a))
	assert_eq(_controller.threats.size(), 0, "enemies must not dodge a heal")


func test_area_heal_is_centred_on_the_caster_when_it_resolves() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.CIRCLE, 0.2, 3.0, 0.4)])
	var ally := _spawn(0, Vector3(6, 0, 0))
	ally.state.apply_damage(50)
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(2)
	assert_true(_controller.is_casting(a))
	a.global_position = Vector3(4.5, 0, 0)  # walked over during the wind-up
	await wait_seconds(0.6)
	assert_eq(ally.state.hp, 70.0, "the heal has no telegraph, so it follows the caster")


func test_heal_of_a_caster_dying_in_the_wind_up_restores_nothing() -> void:
	var a := _spawn(0, Vector3.ZERO, [_heal(Shape.CIRCLE, 0.2, 4.0, 0.5)])
	var ally := _spawn(0, Vector3(2, 0, 0))
	ally.state.apply_damage(50)
	assert_true(_controller.order_ability(a, 0))
	await wait_physics_frames(2)
	a.state.apply_damage(9999)
	await wait_seconds(0.7)
	assert_eq(ally.state.hp, 50.0)
	assert_eq(a.state.heals_cast, 0)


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


func test_knockback_by_a_cast_resolving_first_cancels_a_later_wind_up() -> void:
	# The knocker's cast is stored before the victim's, so the victim's cast is removed while
	# the runner still iterates over this frame's casts.
	var shove := _knockback()
	shove.wind_up = 0.3
	var blast := Fx.ability(&"blast", [D.FIRE], 10.0, 10.0)
	blast.shape = Shape.CIRCLE
	blast.reach = 0.0
	blast.area_size = 3.0
	blast.wind_up = 1.0
	var a := _spawn(0, Vector3(0, 0, 1), [shove])
	var b := _spawn(1, Vector3(0, 0, -1), [blast])
	assert_true(_controller.order_ability(a, 0, b))
	assert_true(_controller.order_ability(b, 0))
	await wait_physics_frames(2)
	assert_true(_controller.is_casting(a))
	assert_true(_controller.is_casting(b))
	await wait_seconds(0.5)
	assert_false(_controller.is_casting(b), "the wind-up was cancelled")
	await wait_seconds(0.8)
	assert_eq(a.state.hp, a.state.max_hp, "the cancelled blast never went off")
	assert_eq(_controller.threats.size(), 0)


func test_projectile_knockback_pushes_along_the_shot() -> void:
	var bolt := _knockback(3.0)
	bolt.shape = Shape.PROJECTILE
	bolt.reach = 10.0
	bolt.projectile_speed = 15.0
	var a := _spawn(0, Vector3(0, 0, 4), [bolt])
	var b := _spawn(1, Vector3(0, 0, -2))
	assert_true(_controller.order_ability(a, 0, b))
	await wait_physics_frames(2)
	assert_false(_controller.has_ability_order(a), "the shot is in flight")
	a.global_position = Vector3(8, 0, 4)  # the caster moves sideways while the shot flies
	await wait_seconds(1.0)
	assert_lt(b.global_position.z, -4.5, "pushed on along the shot's path")
	assert_almost_eq(b.global_position.x, 0.0, 0.3, "not away from the caster's new spot")


func test_circle_knockback_pushes_every_enemy_in_the_area() -> void:
	var quake := _knockback(3.0)
	quake.shape = Shape.CIRCLE
	quake.reach = 0.0
	quake.area_size = 3.0
	var a := _spawn(0, Vector3.ZERO, [quake])
	var east := _spawn(1, Vector3(2, 0, 0))
	var north := _spawn(1, Vector3(0, 0, -2))
	var far := _spawn(1, Vector3(-6, 0, 0))
	assert_true(_controller.order_ability(a, 0))
	await wait_seconds(0.6)
	assert_gt(east.global_position.x, 4.5)
	assert_lt(north.global_position.z, -4.5)
	assert_almost_eq(far.global_position.x, -6.0, 0.3, "outside the area")


func test_evaded_knockback_does_not_push() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback(3.0)])
	var b := _spawn(1, Vector3(0, 0, -1))
	b.state.make_invulnerable(1.0)
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.6)
	assert_eq(b.state.hp, b.state.max_hp, "evaded")
	assert_gt(b.global_position.z, -1.5, "an evaded hit does not push")


func test_killing_knockback_does_not_push() -> void:
	var a := _spawn(0, Vector3(0, 0, 1), [_knockback(3.0)])
	var b := _spawn(1, Vector3(0, 0, -1))
	b.state.apply_damage(97)
	assert_true(_controller.order_ability(a, 0, b))
	await wait_seconds(0.6)
	assert_false(b.state.is_alive())
	assert_gt(b.global_position.z, -1.5, "corpses are not pushed")


func test_perception_shows_how_long_a_wind_up_lasts() -> void:
	var blast := Fx.ability(&"blast", [D.FIRE], 10.0, 10.0)
	blast.shape = Shape.CIRCLE
	blast.reach = 0.0
	blast.area_size = 3.0
	blast.wind_up = 1.0
	var a := _spawn(0, Vector3(0, 0, 4))
	var b := _spawn(1, Vector3(0, 0, -4), [blast])
	assert_eq(_controller.build_perception(a).enemies[0].wind_up_left, 0.0)
	assert_true(_controller.order_ability(b, 0))
	await wait_seconds(0.1)
	var seen_by_a := _controller.build_perception(a)
	assert_between(seen_by_a.enemies[0].wind_up_left, 0.5, 0.95, "about 0.9 s of 1 s left")
	assert_eq(seen_by_a.me.wind_up_left, 0.0)
	assert_gt(_controller.build_perception(b).me.wind_up_left, 0.0)
