class_name BeastAIController
extends Node
## Runs every registered beast's BeastBrain at a fixed decision rate and executes the
## resulting intents on its BeastActor: movement, basic attacks (damage via core rules),
## dodges. Also carries out manual move orders, which suspend the AI until arrival.
##
## Telegraphed attacks that beasts may dodge are passed in via [member threats].

## Emitted for every basic attack hit (attacker, target, DamageCalculator.Result).
signal hit(attacker: BeastActor, target: BeastActor, result: DamageCalculator.Result)

const TYPE_CONFIG_PATH := "res://data/type_config.tres"
const COMBAT_CONFIG_PATH := "res://data/combat_config.tres"

## Seconds between decisions (~6.7 Hz).
@export var decision_interval: float = 0.15
@export var arena_half_size: float = 15.0

## Active telegraphed attacks, kept up to date by the battle layer.
var threats: Array[Perception.ThreatView] = []

var _actors: Array[BeastActor] = []
var _brains: Dictionary = {}  # BeastActor -> BeastBrain
var _manual_orders: Dictionary = {}  # BeastActor -> true while a move order runs
var _time_to_decision := 0.0
var _calculator := DamageCalculator.new(TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig))
var _config: CombatConfig = load(COMBAT_CONFIG_PATH)


## Adds an actor. Pass [param rng_seed] >= 0 for deterministic dodge rolls.
func register(actor: BeastActor, rng_seed: int = -1) -> void:
	_actors.append(actor)
	_brains[actor] = BeastBrain.new(rng_seed)
	actor.arrived.connect(_on_actor_arrived.bind(actor))


func get_actors() -> Array[BeastActor]:
	return _actors


## Instant order: walk to [param point]; the beast's AI pauses until it arrives.
func order_move(actor: BeastActor, point: Vector3) -> void:
	if not actor.state.is_alive():
		return
	_manual_orders[actor] = true
	actor.set_face_point(null)
	actor.move_to(point)


func has_manual_order(actor: BeastActor) -> bool:
	return _manual_orders.has(actor)


func _physics_process(delta: float) -> void:
	_time_to_decision -= delta
	if _time_to_decision > 0.0:
		return
	_time_to_decision = decision_interval
	for actor in _actors:
		if not is_instance_valid(actor) or not actor.state.is_alive():
			continue
		if actor.is_dashing() or _manual_orders.has(actor):
			continue
		var brain: BeastBrain = _brains[actor]
		_execute(actor, brain.decide(build_perception(actor)))


## Snapshot of the battle from [param actor]'s point of view.
func build_perception(actor: BeastActor) -> Perception:
	var p := Perception.new()
	p.arena_half_size = arena_half_size
	p.me = Perception.BeastView.new(actor.state, actor.global_position)
	for other in _actors:
		if other == actor or not is_instance_valid(other):
			continue
		var view := Perception.BeastView.new(other.state, other.global_position)
		if other.state.team == actor.state.team:
			p.allies.append(view)
		else:
			p.enemies.append(view)
	p.threats.assign(threats)
	return p


func _execute(actor: BeastActor, intent: Intent) -> void:
	match intent.kind:
		Intent.Kind.IDLE:
			actor.stop()
			actor.set_face_point(_position_of(intent.target))
		Intent.Kind.MOVE_TO:
			actor.set_face_point(null)
			actor.move_to(intent.position)
		Intent.Kind.ATTACK:
			_perform_attack(actor, intent.target)
		Intent.Kind.DODGE:
			actor.state.cooldowns.start(BeastBrain.DODGE_COOLDOWN_KEY, _config.auto_dodge_cooldown)
			actor.state.make_invulnerable(_config.dodge_invulnerability)
			actor.dash_to(intent.position)


func _perform_attack(actor: BeastActor, target_state: BeastState) -> void:
	var target := _actor_of(target_state)
	if target == null:
		return
	actor.stop()
	actor.set_face_point(target.global_position)
	var distance := Perception.flat_distance(actor.global_position, target.global_position)
	if not CombatRules.can_basic_attack(actor.state, target_state, distance):
		return
	var result := CombatRules.perform_basic_attack(actor.state, target_state, _calculator)
	actor.play_attack()
	hit.emit(actor, target, result)


func _actor_of(state: BeastState) -> BeastActor:
	for actor in _actors:
		if is_instance_valid(actor) and actor.state == state:
			return actor
	return null


func _position_of(state: BeastState) -> Variant:
	var actor := _actor_of(state) if state != null else null
	return actor.global_position if actor != null else null


func _on_actor_arrived(actor: BeastActor) -> void:
	_manual_orders.erase(actor)
