class_name EnemyCommander
extends Node
## AI trainer of one team (TODO §8). Every [member TrainerProfile.decision_interval] it asks
## a TrainerBrain what to do and carries the orders out after the profile's reaction delay,
## through the same Commander interface the player uses. Runs in game time, so Focus slow
## motion slows the trainer down as well.

const STANCE_DIR := "res://data/stances"

## Switched off, the trainer gives no orders (its beasts still fight on their own).
var enabled := true:
	set(value):
		enabled = value
		if not value:
			_pending.clear()

var _controller: BeastAIController
var _commander: Commander
var _profile: TrainerProfile
var _brain: TrainerBrain
var _stances: Dictionary = {}  # StringName -> StanceData
var _rng_seed := -1
var _time_to_decision := 0.0
var _pending: Array[Array] = []  # [seconds left, TrainerOrder]


func setup(
	controller: BeastAIController, team: int, profile: TrainerProfile, rng_seed: int = -1
) -> void:
	_controller = controller
	_commander = Commander.new(team, ControllerOrders.new(controller))
	_stances = _load_stances()
	_rng_seed = rng_seed
	set_profile(profile)


## Changes difficulty mid-battle; orders already decided still go out.
func set_profile(profile: TrainerProfile) -> void:
	var errors := DataValidator.validate_trainer_profile(profile)
	assert(errors.is_empty(), str(errors))
	_profile = profile
	var heal_decay := _controller.get_config().heal_decay
	_brain = TrainerBrain.new(
		profile, _controller.get_calculator(), _stances, _rng_seed, heal_decay
	)
	_time_to_decision = 0.0


func get_profile() -> TrainerProfile:
	return _profile


func get_team() -> int:
	return _commander.team


func _physics_process(delta: float) -> void:
	if _controller == null or not enabled or not _controller.is_physics_processing():
		return
	_advance_pending(delta)
	_time_to_decision -= delta
	if _time_to_decision > 0.0:
		return
	_time_to_decision = _profile.decision_interval
	_decide()
	_advance_pending(0.0)


func _decide() -> void:
	var team: Array[Perception] = []
	var busy: Array[BeastState] = []
	for actor in _controller.get_actors():
		if not is_instance_valid(actor) or actor.state.team != _commander.team:
			continue
		if not actor.state.is_alive():
			continue
		team.append(_controller.build_perception(actor))
		if _controller.has_ability_order(actor):
			busy.append(actor.state)
	for entry in _pending:
		var waiting: TrainerOrder = entry[1]
		if waiting.kind == TrainerOrder.Kind.ABILITY:
			busy.append(waiting.beast)
	for order in _brain.decide(team, busy):
		if not _is_pending(order):
			_pending.append([_profile.reaction_delay, order])


## Same kind of order for the same beast already waiting (e.g. a stance change).
func _is_pending(order: TrainerOrder) -> bool:
	for entry in _pending:
		var waiting: TrainerOrder = entry[1]
		if waiting.kind == order.kind and waiting.beast == order.beast:
			return true
	return false


func _advance_pending(delta: float) -> void:
	var still_waiting: Array[Array] = []
	for entry in _pending:
		entry[0] -= delta
		if entry[0] <= 0.0:
			(entry[1] as TrainerOrder).execute(_commander)
		else:
			still_waiting.append(entry)
	_pending = still_waiting


static func _load_stances() -> Dictionary:
	var stances := {}
	for file in DirAccess.get_files_at(STANCE_DIR):
		if file.ends_with(".tres"):
			var stance: StanceData = load(STANCE_DIR.path_join(file))
			stances[stance.id] = stance
	return stances
