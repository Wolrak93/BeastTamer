extends GutTest
## Tests for BeastActor: setup, model handling and navigation movement inside the arena.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const CACTORO := "res://assets/models/quaternius_ultimate_monsters/Cactoro.gltf"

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


func test_model_is_scaled_by_species_model_scale() -> void:
	var species := Fx.species()
	species.model_scene = load(CACTORO)
	species.model_scale = 0.5
	var actor := _spawn(0, Vector3.ZERO, species)
	var model := actor.get_node("Model").get_child(0) as Node3D
	assert_almost_eq(model.scale, Vector3.ONE * 0.5, Vector3.ONE * 0.001)


func test_real_model_plays_looping_idle() -> void:
	var species := Fx.species()
	species.model_scene = load(CACTORO)
	var actor := _spawn(0, Vector3.ZERO, species)
	await wait_physics_frames(2)
	var player := actor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	assert_eq(player.current_animation, "Idle")
	assert_eq(player.get_animation("Idle").loop_mode, Animation.LOOP_LINEAR)


func test_pick_animation_prefers_exact_match() -> void:
	var available := PackedStringArray(["Jump_Idle", "Idle", "Walk"])
	assert_eq(BeastActor.pick_animation(available, ["idle"]), "Idle")


func test_pick_animation_falls_back_to_partial_match() -> void:
	var available := PackedStringArray(["Death", "Flying_Idle"])
	assert_eq(BeastActor.pick_animation(available, ["idle"]), "Flying_Idle")


func test_pick_animation_respects_candidate_order() -> void:
	var available := PackedStringArray(["Run", "Walk"])
	assert_eq(BeastActor.pick_animation(available, ["walk", "run"]), "Walk")


func test_pick_animation_returns_empty_when_nothing_matches() -> void:
	assert_eq(BeastActor.pick_animation(PackedStringArray(["Death"]), ["idle"]), "")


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


func test_short_move_is_not_skipped() -> void:
	await _wait_for_navigation()
	var actor := _spawn(0, Vector3(0, 0, 0))
	actor.move_to(Vector3(0.45, 0, 0))
	await wait_until(func() -> bool: return not actor.is_moving(), 2.0)
	assert_gt(actor.global_position.x, 0.25, "a step shorter than a body length still moves")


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


func test_dash_moves_quickly_to_point() -> void:
	await _wait_for_navigation()
	var actor := _spawn(0, Vector3(0, 0, 0))
	actor.dash_to(Vector3(3, 0, 0))
	assert_true(actor.is_dashing())
	await wait_seconds(0.6)
	assert_false(actor.is_dashing())
	assert_lt(actor.global_position.distance_to(Vector3(3, 0, 0)), 0.5)


func test_death_stops_actor_and_disables_collision() -> void:
	var actor := _spawn(0, Vector3(0, 0, 0))
	actor.state.apply_damage(9999)
	await wait_physics_frames(2)
	assert_true(actor.is_dead_visual())
	assert_eq(actor.collision_layer, 0)


func test_state_cooldowns_tick_with_physics() -> void:
	var actor := _spawn()
	actor.state.cooldowns.start(&"x", 0.2)
	await wait_seconds(0.4)
	assert_true(actor.state.cooldowns.is_ready(&"x"))


func test_slowed_beast_covers_less_distance() -> void:
	await _wait_for_navigation()
	var normal := _spawn(0, Vector3(-6, 0, -3))
	var slowed := _spawn(0, Vector3(-6, 0, 3))
	slowed.state.add_status(AbilityData.Effect.SLOW, 10.0, 0.5)
	normal.move_to(Vector3(6, 0, -3))
	slowed.move_to(Vector3(6, 0, 3))
	await wait_seconds(1.0)
	var normal_run := normal.global_position.x + 6.0
	var slowed_run := slowed.global_position.x + 6.0
	assert_gt(normal_run, 2.0, "the normal beast moved")
	assert_almost_eq(slowed_run / normal_run, 0.5, 0.15)


func test_forced_dash_moves_an_immobilized_beast_but_never_a_dead_one() -> void:
	await _wait_for_navigation()
	var actor := _spawn(0, Vector3.ZERO)
	actor.state.add_status(AbilityData.Effect.IMMOBILIZE, 10.0)
	actor.dash_to(Vector3(3, 0, 0))
	assert_false(actor.is_dashing(), "an immobilized beast cannot dash on its own")
	actor.dash_to(Vector3(3, 0, 0), true)
	await wait_seconds(0.6)
	assert_lt(actor.global_position.distance_to(Vector3(3, 0, 0)), 0.5)
	var dead := _spawn(0, Vector3(0, 0, 5))
	dead.state.apply_damage(roundi(dead.state.max_hp))
	await wait_physics_frames(2)
	dead.dash_to(Vector3(3, 0, 5), true)
	assert_false(dead.is_dashing(), "a dead beast is never pushed")
	await wait_seconds(0.4)
	assert_lt(dead.global_position.distance_to(Vector3(0, 0, 5)), 0.2)
