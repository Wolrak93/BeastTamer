extends GutTest
## Tests for BeastAIController: brains drive actors, attacks deal damage, dodges and orders.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")

var _arena: Arena
var _controller: BeastAIController


func before_each() -> void:
	_arena = ARENA_SCENE.instantiate()
	add_child_autofree(_arena)
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_arena.add_child(_controller)
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)


func _spawn(team: int, at: Vector3, reach: float = 2.0) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	var species := Fx.species()
	species.basic_attack.reach = reach
	actor.setup(species, team)
	_arena.add_child(actor)
	actor.global_position = at
	_controller.register(actor, 42 + team)
	return actor


func test_beasts_in_reach_damage_each_other() -> void:
	var a := _spawn(0, Vector3(0, 0, 0.8))
	var b := _spawn(1, Vector3(0, 0, -0.8))
	await wait_seconds(1.0)
	assert_lt(a.state.hp, a.state.max_hp)
	assert_lt(b.state.hp, b.state.max_hp)


func test_hit_signal_reports_damage() -> void:
	var a := _spawn(0, Vector3(0, 0, 0.8))
	_spawn(1, Vector3(0, 0, -0.8))
	watch_signals(_controller)
	await wait_seconds(0.6)
	assert_signal_emitted(_controller, "hit")
	var params: Array = get_signal_parameters(_controller, "hit")
	assert_true(params[0] is BeastActor)
	assert_true(params[1] is BeastActor)
	assert_gt((params[2] as DamageCalculator.Result).amount, 0)
	assert_ne(params[0], params[1])
	assert_true(params[0] == a or params[1] == a)


## Regression: just outside reach, the brain asks for a short step that the actor used to
## treat as "already arrived" -> both beasts stood still forever.
func test_beasts_just_outside_reach_close_in_and_fight() -> void:
	var a := _spawn(0, Vector3(0, 0, 1.15), 2.2)
	var b := _spawn(1, Vector3(0, 0, -1.15), 2.2)
	await wait_seconds(1.5)
	assert_lt(a.state.hp, a.state.max_hp)
	assert_lt(b.state.hp, b.state.max_hp)


func test_beasts_approach_distant_enemies() -> void:
	var a := _spawn(0, Vector3(0, 0, 6))
	var b := _spawn(1, Vector3(0, 0, -6))
	await wait_seconds(2.0)
	assert_lt(a.global_position.distance_to(b.global_position), 6.0)


func test_dead_beasts_are_ignored_as_targets() -> void:
	var a := _spawn(0, Vector3(0, 0, 0.8))
	var b := _spawn(1, Vector3(0, 0, -0.8))
	b.state.apply_damage(9999)
	await wait_seconds(0.6)
	assert_eq(a.state.hp, a.state.max_hp, "dead beasts do not fight back")
	assert_null(a.state.current_target)


func test_threat_makes_reflexive_beast_dodge() -> void:
	var a := _spawn(0, Vector3(0, 0, 4))
	a.state.stats = Fx.stats(100, 10, 10, 1.0, {Stat.Type.REFLEX: 1000000})
	a.state.set_stance(Fx.stance(&"evasive"))
	_spawn(1, Vector3(0, 0, -6))
	_controller.threats.append(
		Perception.ThreatView.new(1, Vector3(0, 0, 4), 2.0, 1.0, 1, Fx.NEUTRAL_STAT)
	)
	await wait_seconds(0.8)
	assert_gt(Vector2(a.global_position.x, a.global_position.z - 4).length(), 2.0, "left the area")
	assert_false(a.state.cooldowns.is_ready(BeastBrain.DODGE_COOLDOWN_KEY))


func test_manual_move_order_overrides_ai_until_arrival() -> void:
	var a := _spawn(0, Vector3(0, 0, 0.8))
	_spawn(1, Vector3(0, 0, -0.8))
	_controller.order_move(a, Vector3(8, 0, 8))
	await wait_seconds(0.5)
	assert_gt(a.global_position.distance_to(Vector3(0, 0, 0.8)), 0.8, "follows the order")
	assert_true(_controller.has_manual_order(a))
	await wait_until(func() -> bool: return not _controller.has_manual_order(a), 6.0)
	assert_lt(a.global_position.distance_to(Vector3(8, 0, 8)), 1.0)


func _spawn_dummy(team: int, at: Vector3) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(Fx.dummy_species(), team)
	_arena.add_child(actor)
	actor.global_position = at
	_controller.register(actor, 42 + team)
	return actor


func test_dummy_never_moves_or_attacks() -> void:
	var beast := _spawn(0, Vector3(0, 0, 3))
	var dummy := _spawn_dummy(1, Vector3(0, 0, -3))
	var hit: bool = await wait_until(
		func() -> bool: return dummy.state.hp < dummy.state.max_hp, 4.0
	)
	assert_true(hit, "the beast walked over and hit it")
	await wait_seconds(1.0)
	assert_lt(dummy.global_position.distance_to(Vector3(0, 0, -3)), 0.1, "it stays put")
	assert_eq(beast.state.hp, beast.state.max_hp, "it never attacks")


func test_dummy_takes_no_orders() -> void:
	var beast := _spawn(0, Vector3(0, 0, 3))
	var dummy := _spawn_dummy(1, Vector3(0, 0, -3))
	var specials: Array[AbilityData] = [Fx.ability(&"jab")]
	dummy.state.species.specials = specials
	_controller.order_move(dummy, Vector3(5, 0, 5))
	assert_false(_controller.has_manual_order(dummy))
	assert_false(_controller.order_dodge(dummy))
	assert_false(_controller.order_ability(dummy, 0, beast))
