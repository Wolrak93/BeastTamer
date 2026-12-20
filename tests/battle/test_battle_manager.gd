extends GutTest
## Tests for BattleManager: spawning N beasts per team, countdown, win detection and Focus.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ARENA_SCENE := preload("res://battle/arena/arena.tscn")

var _arena: Arena
var _controller: BeastAIController
var _manager: BattleManager


func before_each() -> void:
	_arena = ARENA_SCENE.instantiate()
	add_child_autofree(_arena)
	_controller = BeastAIController.new()
	_controller.arena_half_size = _arena.half_size
	_controller.autonomous = false
	_arena.add_child(_controller)
	await wait_until(func() -> bool: return _arena.is_navigation_ready, 3.0)


func after_each() -> void:
	Engine.time_scale = 1.0


func _start(countdown: float, team_sizes: Array = [2, 2]) -> void:
	var config := CombatConfig.new()
	config.battle_countdown = countdown
	var teams := []
	for size: int in team_sizes:
		var team := []
		for i in size:
			team.append(Combatant.new(Fx.species()))
		teams.append(team)
	_manager = BattleManager.new()
	add_child_autofree(_manager)
	watch_signals(_manager)
	_manager.setup(_arena, _controller, teams, config)


func _kill_team(team: int) -> void:
	for actor in _manager.get_actors():
		if actor.state.team == team:
			actor.state.apply_damage(9999)


func test_spawns_every_team_with_its_own_size() -> void:
	_start(0.0, [2, 3])
	var actors := _manager.get_actors()
	assert_eq(actors.size(), 5)
	assert_eq(actors.filter(func(a: BeastActor) -> bool: return a.state.team == 1).size(), 3)
	assert_eq(_controller.get_actors().size(), 5, "registered with the controller")
	assert_ne(actors[0].global_position, actors[1].global_position)


func test_counts_down_before_the_fight() -> void:
	var seen := []
	_start(1.5)
	_manager.countdown_changed.connect(func(seconds: int) -> void: seen.append(seconds))
	await wait_physics_frames(1)
	assert_eq(_manager.get_phase(), BattleManager.Phase.COUNTDOWN)
	assert_false(_controller.is_physics_processing(), "beasts wait")
	await wait_seconds(1.8)
	assert_eq(seen, [2, 1, 0], "signals connected right after setup see the whole countdown")
	assert_eq(_manager.get_phase(), BattleManager.Phase.FIGHTING)
	assert_true(_controller.is_physics_processing())
	assert_signal_emitted(_manager, "battle_started")


func test_zero_countdown_starts_at_once() -> void:
	_start(0.0)
	await wait_physics_frames(2)
	assert_eq(_manager.get_phase(), BattleManager.Phase.FIGHTING)


func test_last_team_standing_wins_once() -> void:
	_start(0.0)
	await wait_physics_frames(2)
	_kill_team(1)
	await wait_physics_frames(3)
	assert_eq(_manager.get_phase(), BattleManager.Phase.OVER)
	assert_eq(_manager.get_winner(), 0)
	assert_signal_emit_count(_manager, "battle_ended", 1)
	assert_signal_emitted_with_parameters(_manager, "battle_ended", [0])


func test_draw_when_both_teams_fall_together() -> void:
	_start(0.0)
	await wait_physics_frames(2)
	_kill_team(0)
	_kill_team(1)
	await wait_physics_frames(3)
	assert_eq(_manager.get_winner(), BattleRules.DRAW)


func test_battle_end_stops_focus_slow_motion() -> void:
	_start(0.0)
	await wait_physics_frames(2)
	assert_true(_manager.get_focus().toggle())
	_kill_team(1)
	await wait_physics_frames(3)
	assert_false(_manager.get_focus().meter.is_active())
	assert_eq(Engine.time_scale, 1.0)


func test_fight_time_excludes_the_countdown() -> void:
	_start(0.5)
	await wait_seconds(0.9)
	_kill_team(1)
	await wait_physics_frames(3)
	assert_between(_manager.get_fight_time(), 0.2, 0.6)


func test_battle_against_dummies_is_practice_and_does_not_end() -> void:
	var config := CombatConfig.new()
	config.battle_countdown = 0.1
	_manager = BattleManager.new()
	add_child_autofree(_manager)
	watch_signals(_manager)
	_manager.setup(
		_arena,
		_controller,
		[[Combatant.new(Fx.species())], [Combatant.new(Fx.dummy_species())]],
		config
	)
	assert_true(_manager.is_practice())
	await wait_seconds(0.3)
	# A "lethal" hit on the only dummy must not end a practice battle either.
	_manager.get_actors()[1].state.apply_damage(99999)
	await wait_physics_frames(3)
	assert_eq(_manager.get_phase(), BattleManager.Phase.FIGHTING)
	assert_signal_not_emitted(_manager, "battle_ended")


func test_spawns_each_beast_at_its_level() -> void:
	var stat_config := StatConfig.new()
	stat_config.default_level = 90
	_manager = BattleManager.new()
	add_child_autofree(_manager)
	var teams := [[Combatant.new(Fx.species(), 140)], [Combatant.new(Fx.species())]]
	_manager.setup(_arena, _controller, teams, CombatConfig.new(), stat_config)
	var actors := _manager.get_actors()
	assert_eq(actors[0].state.stats.level, 140)
	assert_eq(actors[1].state.stats.level, 90, "level 0 = the config's default level")


func test_spawns_each_beast_with_its_ivs_and_training() -> void:
	var stat_config := StatConfig.new()
	var ivs: Array[int] = []
	ivs.resize(Stat.Type.size())
	ivs.fill(31)
	var training: Array[int] = []
	training.resize(Stat.Type.size())
	training.fill(0)
	training[Stat.Type.STRENGTH] = 63
	var species := Fx.species()
	_manager = BattleManager.new()
	add_child_autofree(_manager)
	var teams := [
		[Combatant.new(species, 128, ivs, training)],
		[Combatant.new(Fx.species(), 128)],
	]
	_manager.setup(_arena, _controller, teams, CombatConfig.new(), stat_config)
	var actors := _manager.get_actors()
	var expected := StatBlock.compute(species, 128, stat_config, ivs, training)
	var neutral := StatBlock.compute(species, 128, stat_config)
	for stat in Stat.all():
		assert_eq(
			actors[0].state.stats.get_value(stat), expected.get_value(stat), Stat.display_name(stat)
		)
	assert_eq(
		actors[1].state.stats.get_value(Stat.Type.STRENGTH), neutral.get_value(Stat.Type.STRENGTH)
	)
	assert_gt(expected.get_value(Stat.Type.STRENGTH), neutral.get_value(Stat.Type.STRENGTH))
