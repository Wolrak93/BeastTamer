class_name BeastAIController
extends Node
## Runs every registered beast's BeastBrain at a fixed decision rate and executes the
## resulting intents on its BeastActor: movement, basic attacks (damage via core rules),
## dodges. Also carries out instant orders: move (AI paused until arrival) and special
## abilities (AI paused until the ability resolved; executed by AbilityRunner).
##
## Telegraphed attacks that beasts may dodge are listed in [member threats].

## Emitted for every hit, basic attack or special (evaded hits included).
signal hit(
	attacker: BeastActor,
	target: BeastActor,
	result: DamageCalculator.Result,
	ability: AbilityData,
)
## Emitted for every beast a HEAL restored HP to; [param ability] is the heal.
signal healed(healer: BeastActor, target: BeastActor, amount: int, ability: AbilityData)

const TYPE_CONFIG_PATH := "res://data/type_config.tres"
const COMBAT_CONFIG_PATH := "res://data/combat_config.tres"

## Seconds between decisions (~6.7 Hz).
@export var decision_interval: float = 0.15
@export var arena_half_size: float = 15.0
## When false, brains do not run (beasts only follow orders). Used by tests.
@export var autonomous: bool = true

## Active telegraphed attacks, kept up to date by the battle layer.
var threats: Array[Perception.ThreatView] = []

var _actors: Array[BeastActor] = []
var _brains: Dictionary = {}  # BeastActor -> BeastBrain
var _manual_orders: Dictionary = {}  # BeastActor -> true while a move order runs
var _time_to_decision := 0.0
var _calculator := DamageCalculator.new(TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig))
var _config: CombatConfig = load(COMBAT_CONFIG_PATH)
var _abilities: AbilityRunner


func _init() -> void:
	_abilities = AbilityRunner.new(self)
	_abilities.name = "AbilityRunner"
	_abilities.hit.connect(
		func(a: BeastActor, t: BeastActor, r: DamageCalculator.Result, ab: AbilityData) -> void:
			hit.emit(a, t, r, ab)
	)
	_abilities.healed.connect(
		func(healer: BeastActor, target: BeastActor, amount: int, ability: AbilityData) -> void:
			healed.emit(healer, target, amount, ability)
	)
	add_child(_abilities)


## Adds an actor. Pass [param rng_seed] >= 0 for deterministic dodge rolls.
func register(actor: BeastActor, rng_seed: int = -1) -> void:
	_actors.append(actor)
	_brains[actor] = BeastBrain.new(rng_seed)
	actor.arrived.connect(_on_actor_arrived.bind(actor))


func get_actors() -> Array[BeastActor]:
	return _actors


## Instant order: walk to [param point]; the beast's AI pauses until it arrives.
func order_move(actor: BeastActor, point: Vector3) -> void:
	if not actor.state.is_alive() or _is_dummy(actor):
		return
	_abilities.cancel_order(actor)
	_manual_orders[actor] = true
	actor.set_face_point(null)
	actor.move_to(point)


func has_manual_order(actor: BeastActor) -> bool:
	return _manual_orders.has(actor)


## Ends a move order early; the brain takes over again.
func clear_manual_order(actor: BeastActor) -> void:
	_manual_orders.erase(actor)


## Instant order "Dodge now!": dash out of a telegraph or away from the nearest enemy,
## briefly invulnerable. Interrupts the beast's own wind-up. Has its own cooldown.
func order_dodge(actor: BeastActor) -> bool:
	var state := actor.state
	if not state.is_alive() or state.is_immobilized() or actor.is_dashing() or _is_dummy(actor):
		return false
	if not state.cooldowns.is_ready(BeastBrain.DODGE_NOW_COOLDOWN_KEY):
		return false
	var point := BeastBrain.manual_dodge_point(build_perception(actor), _config.dodge_distance)
	_abilities.interrupt(actor)
	_manual_orders.erase(actor)
	state.cooldowns.start(BeastBrain.DODGE_NOW_COOLDOWN_KEY, _config.dodge_now_cooldown)
	state.make_invulnerable(_config.dodge_invulnerability)
	actor.dash_to(point)
	return true


## KNOCKBACK: pushes [param target] [param distance] meters away from the point [param from].
## Cancels its ability order or wind-up and its move order, and moves it even when immobilized.
func knock_back(from: Vector3, target: BeastActor, distance: float) -> void:
	var point := AbilityRules.knockback_point(
		from, target.global_position, distance, arena_half_size
	)
	_abilities.interrupt(target)
	_manual_orders.erase(target)
	target.dash_to(point, true)


func get_config() -> CombatConfig:
	return _config


## Instant order: use special [param slot] (0-based) on [param target] (null for abilities
## without a target). The beast walks into reach first. Returns false if not possible now.
func order_ability(actor: BeastActor, slot: int, target: BeastActor = null) -> bool:
	var specials := actor.state.species.specials
	if slot < 0 or slot >= specials.size() or not actor.state.is_alive() or _is_dummy(actor):
		return false
	if not _abilities.order(actor, specials[slot], target):
		return false
	_manual_orders.erase(actor)
	return true


## True while the actor follows a special ability order or winds it up.
func has_ability_order(actor: BeastActor) -> bool:
	return _abilities.is_busy(actor)


## True while the actor winds up a special ability.
func is_casting(actor: BeastActor) -> bool:
	return _abilities.is_casting(actor)


func get_calculator() -> DamageCalculator:
	return _calculator


func _physics_process(delta: float) -> void:
	_time_to_decision -= delta
	if _time_to_decision > 0.0:
		return
	_time_to_decision = decision_interval
	if not autonomous:
		return
	for actor in _actors:
		if not is_instance_valid(actor) or not actor.state.is_alive():
			continue
		if actor.is_dashing() or _manual_orders.has(actor) or _abilities.is_busy(actor):
			continue
		if _is_dummy(actor):
			continue
		var brain: BeastBrain = _brains[actor]
		_execute(actor, brain.decide(build_perception(actor)))


## Snapshot of the battle from [param actor]'s point of view.
func build_perception(actor: BeastActor) -> Perception:
	var p := Perception.new()
	p.arena_half_size = arena_half_size
	p.me = _view_of(actor)
	for other in _actors:
		if other == actor or not is_instance_valid(other):
			continue
		var view := _view_of(other)
		if other.state.team == actor.state.team:
			p.allies.append(view)
		else:
			p.enemies.append(view)
	p.threats.assign(threats)
	return p


func _view_of(actor: BeastActor) -> Perception.BeastView:
	var view := Perception.BeastView.new(actor.state, actor.global_position)
	view.wind_up_left = _abilities.get_wind_up_left(actor)
	return view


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
	var target := actor_of(target_state)
	if target == null:
		return
	actor.stop()
	actor.set_face_point(target.global_position)
	var distance := Perception.flat_distance(actor.global_position, target.global_position)
	if not CombatRules.can_basic_attack(actor.state, target_state, distance):
		return
	var result := CombatRules.perform_basic_attack(actor.state, target_state, _calculator)
	actor.play_attack()
	hit.emit(actor, target, result, actor.state.species.basic_attack)


## The registered actor of [param state], or null.
func actor_of(state: BeastState) -> BeastActor:
	for actor in _actors:
		if is_instance_valid(actor) and actor.state == state:
			return actor
	return null


func _position_of(state: BeastState) -> Variant:
	var actor := actor_of(state) if state != null else null
	return actor.global_position if actor != null else null


func _on_actor_arrived(actor: BeastActor) -> void:
	_manual_orders.erase(actor)


## Training dummies (Cycle 2 spec §7) never act: no brain, no orders. Effects such as a
## knockback still move them.
func _is_dummy(actor: BeastActor) -> bool:
	return actor.state.species.training_dummy
