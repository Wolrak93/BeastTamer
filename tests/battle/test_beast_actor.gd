extends GutTest
## Tests for BeastActor: setup, model handling and navigation movement inside the arena.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")

var _arena: Arena


func before_each() -> void:
	_arena = ARENA_SCENE.instantiate()
	add_child_autofree(_arena)


func _spawn(
	team: int = 0, at: Vector3 = Vector3.ZERO, species: BeastSpeciesData = null
) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(species if species else Fx.species(), team)
	_arena.add_child(actor)
	actor.global_position = at
	return actor


func _wait_for_navigation() -> void:
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)


func test_setup_creates_runtime_state() -> void:
	var species := Fx.species([], 10.0, 10.0, 120.0)
	var actor := _spawn(1, Vector3.ZERO, species)
	assert_not_null(actor.state)
	assert_eq(actor.state.species, species)
	assert_eq(actor.state.team, 1)
	assert_eq(actor.state.hp, 120.0)


func test_uses_placeholder_without_model() -> void:
	var actor := _spawn()
	assert_not_null(actor.get_node_or_null("Model/Placeholder"))


func test_uses_species_model_when_given() -> void:
	var model := Node3D.new()
	model.name = "FancyModel"
	var packed := PackedScene.new()
	packed.pack(model)
	model.free()
	var species := Fx.species()
	species.model_scene = packed
	var actor := _spawn(0, Vector3.ZERO, species)
	assert_not_null(actor.get_node_or_null("Model/FancyModel"))
	assert_null(actor.get_node_or_null("Model/Placeholder"))


func test_teams_have_different_indicator_colors() -> void:
	var a := _spawn(0, Vector3(-3, 0, 0))
	var b := _spawn(1, Vector3(3, 0, 0))
	assert_ne(a.get_team_color(), b.get_team_color())


func test_moves_to_target_and_arrives() -> void:
	await _wait_for_navigation()
	var actor := _spawn(0, Vector3(-5, 0, 0))
	watch_signals(actor)
	actor.move_to(Vector3(5, 0, 0))
	await wait_until(func() -> bool: return not actor.is_moving(), 6.0)
	assert_lt(actor.global_position.distance_to(Vector3(5, 0, 0)), 1.0)
	assert_signal_emitted(actor, "arrived")


func test_immobilized_beast_does_not_move() -> void:
	await _wait_for_navigation()
	var actor := _spawn(0, Vector3(-5, 0, 0))
	actor.state.add_status(AbilityData.Effect.IMMOBILIZE, 10.0)
	actor.move_to(Vector3(5, 0, 0))
	await wait_seconds(0.5)
	assert_lt(actor.global_position.distance_to(Vector3(-5, 0, 0)), 0.2)


func test_dead_beast_does_not_move() -> void:
	await _wait_for_navigation()
	var actor := _spawn(0, Vector3(-5, 0, 0))
	actor.state.apply_damage(9999)
	actor.move_to(Vector3(5, 0, 0))
	await wait_seconds(0.5)
	assert_lt(actor.global_position.distance_to(Vector3(-5, 0, 0)), 0.2)


func test_state_cooldowns_tick_with_physics() -> void:
	var actor := _spawn()
	actor.state.cooldowns.start(&"x", 0.2)
	await wait_seconds(0.4)
	assert_true(actor.state.cooldowns.is_ready(&"x"))
