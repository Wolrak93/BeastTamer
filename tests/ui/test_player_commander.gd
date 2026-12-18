extends GutTest
## Tests for PlayerCommander: selection, specials on hovered target, right-click orders,
## stance and "Dodge now!". Input mapping is thin; the tests call the actions directly.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")

var _arena: Arena
var _controller: BeastAIController
var _player: PlayerCommander
var _blue: Array[BeastActor] = []
var _red: Array[BeastActor] = []


func before_each() -> void:
	_arena = ARENA_SCENE.instantiate()
	add_child_autofree(_arena)
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_controller.autonomous = false
	_arena.add_child(_controller)
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)
	_blue = [_spawn(0, Vector3(-2, 0, 4)), _spawn(0, Vector3(2, 0, 4))]
	_red = [_spawn(1, Vector3(-2, 0, -2)), _spawn(1, Vector3(4, 0, -6))]
	_player = PlayerCommander.new()
	add_child_autofree(_player)
	_player.setup(_controller, null, 0)


func _spawn(team: int, at: Vector3) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	var species := Fx.species()
	var strike := Fx.ability(&"long_strike", [DamageType.Type.FIRE], 10.0, 5.0)
	strike.reach = 30.0
	var guard := Fx.ability(&"guard", [], 0.0, 5.0)
	guard.shape = AbilityData.Shape.SELF
	guard.effect = AbilityData.Effect.SHIELD
	guard.effect_duration = 2.0
	guard.effect_magnitude = 0.5
	species.specials.assign([strike, guard])
	actor.setup(species, team)
	_arena.add_child(actor)
	actor.global_position = at
	_controller.register(actor)
	return actor


func _damaged(actor: BeastActor) -> bool:
	return actor.state.hp < actor.state.max_hp


func test_first_own_beast_is_selected() -> void:
	assert_eq(_player.get_selected(), _blue[0])
	assert_true(_blue[0].is_selected())


func test_select_by_index_and_cycle() -> void:
	_player.select(1)
	assert_eq(_player.get_selected(), _blue[1])
	assert_false(_blue[0].is_selected())
	_player.select(7)
	assert_eq(_player.get_selected(), _blue[1], "invalid index ignored")
	_player.select_next()
	assert_eq(_player.get_selected(), _blue[0])


func test_enemies_cannot_be_selected() -> void:
	_player.select_actor(_red[0])
	assert_eq(_player.get_selected(), _blue[0])


func test_dead_selection_moves_to_next_living_beast() -> void:
	_blue[0].state.apply_damage(9999)
	await wait_process_frames(2)
	assert_eq(_player.get_selected(), _blue[1])
	_player.select(0)
	assert_eq(_player.get_selected(), _blue[1], "dead beasts cannot be selected")


func test_selection_changed_signal() -> void:
	watch_signals(_player)
	_player.select(1)
	assert_signal_emitted_with_parameters(_player, "selection_changed", [_blue[1]])


func test_special_hits_hovered_enemy() -> void:
	_player.set_hovered_actor(_red[1])
	assert_true(_player.use_special(0))
	await wait_physics_frames(3)
	assert_true(_damaged(_red[1]))
	assert_false(_damaged(_red[0]))


func test_special_without_hover_uses_nearest_enemy() -> void:
	assert_true(_player.use_special(0))
	await wait_physics_frames(3)
	assert_true(_damaged(_red[0]))


func test_self_special_needs_no_target() -> void:
	assert_true(_player.use_special(1))
	await wait_physics_frames(3)
	assert_true(_blue[0].state.has_status(AbilityData.Effect.SHIELD))


func test_rejected_special_is_reported() -> void:
	watch_signals(_player)
	assert_false(_player.use_special(3), "no fourth special")
	assert_signal_emitted_with_parameters(_player, "special_rejected", [3])


func test_right_click_enemy_focuses_it() -> void:
	_player.command_at(_red[1], Vector3.ZERO)
	assert_eq(_blue[0].state.target_priority.ordered[0], _red[1].state)


func test_right_click_ground_moves_selected() -> void:
	_player.command_at(null, Vector3(6, 0, 6))
	assert_true(_controller.has_manual_order(_blue[0]))
	assert_false(_controller.has_manual_order(_blue[1]))


func test_stance_and_dodge_apply_to_selected() -> void:
	_player.select(1)
	_player.set_stance(Fx.stance(&"evasive"))
	assert_eq(_blue[1].state.stance.id, &"evasive")
	assert_eq(_blue[0].state.stance.id, &"balanced")
	assert_true(_player.dodge_now())
	assert_true(_blue[1].is_dashing())


func test_hover_marks_actor() -> void:
	_player.set_hovered_actor(_red[0])
	assert_true(_red[0].is_hovered())
	_player.set_hovered_actor(null)
	assert_false(_red[0].is_hovered())


func test_focus_toggle_and_rejection() -> void:
	var focus := FocusController.new()
	add_child_autofree(focus)
	_player.set_focus(focus)
	assert_true(_player.toggle_focus())
	assert_false(_player.toggle_focus())
	focus.toggle()
	focus.advance(100.0)
	watch_signals(_player)
	assert_false(_player.toggle_focus(), "empty meter")
	assert_signal_emitted(_player, "focus_rejected")
	Engine.time_scale = 1.0


func test_target_of_the_selected_beast_is_marked() -> void:
	_blue[0].state.current_target = _red[1].state
	await wait_process_frames(2)
	assert_true(_red[1].is_targeted())
	assert_false(_red[0].is_targeted())
	_player.select_actor(_blue[1])
	await wait_process_frames(2)
	assert_false(_red[1].is_targeted(), "the new selection has no target")


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)


func test_disabled_commander_ignores_input_and_clears_markers() -> void:
	_blue[0].state.current_target = _red[0].state
	await wait_process_frames(2)
	_player.enabled = false
	_press("ability_1")
	await wait_physics_frames(3)
	assert_false(_damaged(_red[0]))
	assert_false(_red[0].is_targeted())
	_player.enabled = true
	_press("ability_1")
	await wait_physics_frames(3)
	assert_true(_damaged(_red[0]), "input works again once enabled")


func test_r_key_uses_the_fourth_special() -> void:
	var species := _blue[0].state.species
	var strike: AbilityData = species.specials[0]
	var fillers: Array = []
	for i in 3:
		fillers.append(Fx.ability(StringName("filler_%d" % i), [DamageType.Type.FIRE], 10.0, 5.0))
	species.specials.assign(fillers + [strike])
	_blue[0].state.current_target = _red[0].state
	await wait_process_frames(2)
	_press("ability_4")
	await wait_physics_frames(3)
	assert_true(_damaged(_red[0]), "R casts the long strike in slot 4")
