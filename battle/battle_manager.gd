class_name BattleManager
extends Node
## Runs one battle (design spec §5.2): spawns the teams (any number of teams, any size),
## counts down "3, 2, 1, Fight!" once the arena's navigation is ready, then lets the beasts
## fight and ends the battle when at most one team is left (BattleRules); a practice battle
## against training dummies never ends. Owns the player's Focus slow motion, which it switches
## off when the battle ends. The countdown starts in the frame after setup at the earliest, so
## signals connected right after setup see all of it.

signal countdown_changed(seconds_left: int)
signal battle_started
signal battle_ended(winner: int)

enum Phase { SETUP, COUNTDOWN, FIGHTING, OVER }

const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const COMBAT_CONFIG_PATH := "res://data/combat_config.tres"

var _arena: Arena
var _controller: BeastAIController
var _config: CombatConfig
var _stat_config: StatConfig
var _focus: FocusController
var _actors: Array[BeastActor] = []
var _phase := Phase.SETUP
var _countdown_left := 0.0
var _shown_seconds := -1
var _fight_time := 0.0
var _winner := BattleRules.ONGOING


## [param teams]: one Array of Combatant per team (index = team id), see
## BattleSetup.get_lineups. [param config] defaults to data/combat_config.tres,
## [param stat_config] to data/stat_config.tres.
func setup(
	arena: Arena,
	controller: BeastAIController,
	teams: Array,
	config: CombatConfig = null,
	stat_config: StatConfig = null,
) -> void:
	_arena = arena
	_controller = controller
	_config = config if config != null else load(COMBAT_CONFIG_PATH) as CombatConfig
	_stat_config = (
		stat_config if stat_config != null else load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	)
	_controller.set_physics_process(false)
	_focus = FocusController.new(_config)
	_focus.name = "FocusController"
	add_child(_focus)
	for team in teams.size():
		var lineup: Array = teams[team]
		for i in lineup.size():
			_spawn(lineup[i], team, i, lineup.size())
	if arena.is_navigation_ready:
		_start_countdown.call_deferred()  # callers may still connect signals after setup
	else:
		arena.navigation_ready.connect(_start_countdown, CONNECT_ONE_SHOT)


func get_actors() -> Array[BeastActor]:
	return _actors


func get_phase() -> Phase:
	return _phase


## Winning team id, BattleRules.DRAW, or BattleRules.ONGOING before the end.
func get_winner() -> int:
	return _winner


## Seconds of fighting so far (without the countdown).
func get_fight_time() -> float:
	return _fight_time


func get_focus() -> FocusController:
	return _focus


## Whether this is a practice battle against training dummies (it never ends on its own).
func is_practice() -> bool:
	return BattleRules.is_practice(_states())


## Starts the same battle again from the beginning by reloading the current scene, so random
## members are drawn anew. BattleScene replays via GameSession instead (same beasts) and
## falls back to this only without a session.
func restart() -> void:
	get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	match _phase:
		Phase.COUNTDOWN:
			_countdown_left -= delta
			_announce_countdown()
		Phase.FIGHTING:
			_fight_time += delta
			_check_winner()


func _spawn(combatant: Combatant, team: int, index: int, count: int) -> void:
	var level := combatant.level if combatant.level > 0 else _stat_config.default_level
	var stats := StatBlock.compute(
		combatant.species, level, _stat_config, combatant.ivs, combatant.training, combatant.defects
	)
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(combatant.species, team, stats, BeastModel.appearance_of(combatant.genome))
	_arena.add_child(actor)
	actor.global_position = _arena.get_spawn_position(team, index, count)
	actor.face_direction(_arena.get_spawn_facing(team))
	_controller.register(actor)
	_actors.append(actor)


func _start_countdown() -> void:
	_phase = Phase.COUNTDOWN
	_countdown_left = _config.battle_countdown
	_announce_countdown()


func _announce_countdown() -> void:
	var seconds := maxi(ceili(_countdown_left), 0)
	if seconds != _shown_seconds:
		_shown_seconds = seconds
		countdown_changed.emit(seconds)
	if _countdown_left <= 0.0:
		_phase = Phase.FIGHTING
		_controller.set_physics_process(true)
		battle_started.emit()


func _check_winner() -> void:
	var winner := BattleRules.winner(_states())
	if winner == BattleRules.ONGOING:
		return
	_winner = winner
	_phase = Phase.OVER
	_focus.stop()
	battle_ended.emit(winner)


func _states() -> Array[BeastState]:
	var states: Array[BeastState] = []
	for actor in _actors:
		states.append(actor.state)
	return states
