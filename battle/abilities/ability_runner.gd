class_name AbilityRunner
extends Node
## Executes ordered special abilities (design spec §3.3/§3.4): walks the caster into reach,
## winds up (area attacks show a ground telegraph and register a dodgeable threat, not heals), then
## resolves by shape. Rules (reach, areas, damage, effects) come from AbilityRules.
##
## Owned by BeastAIController, which provides actors, threats and the damage calculator.

signal hit(
	attacker: BeastActor,
	target: BeastActor,
	result: DamageCalculator.Result,
	ability: AbilityData,
)
## Emitted for every beast a HEAL restored HP to; [param ability] is the heal.
signal healed(healer: BeastActor, target: BeastActor, amount: int, ability: AbilityData)

const Shape = AbilityData.Shape
const Effect = AbilityData.Effect
## Extra meters a SINGLE target may have moved away during the wind-up and still be hit.
const SINGLE_LEEWAY := 1.0
## Hit radius of projectiles and dashes around their path.
const PATH_HIT_RADIUS := 0.8
## A dash runs this far past its target (it passes through).
const DASH_OVERSHOOT := 1.5
const PROJECTILE_HEIGHT := 1.0
const PROJECTILE_RADIUS := 0.22
## Re-path towards a moving target only after it moved this far.
const REPATH_DISTANCE := 0.5


## A queued order: approach until in reach, then cast.
class Order:
	extends RefCounted
	var ability: AbilityData
	var target: BeastActor
	var last_path_target := Vector3.INF


## A cast in its wind-up.
class Cast:
	extends RefCounted
	var ability: AbilityData
	var target: BeastActor
	var origin: Vector3
	var aim: Vector3
	var time_left: float
	var threat: Perception.ThreatView
	var telegraph: Telegraph


## A projectile in flight.
class Shot:
	extends RefCounted
	var caster: BeastActor
	var ability: AbilityData
	var node: Node3D
	var direction: Vector3
	var travelled := 0.0


var _controller: BeastAIController
var _orders: Dictionary = {}  # BeastActor -> Order
var _casts: Dictionary = {}  # BeastActor -> Cast
var _shots: Array[Shot] = []
var _next_threat_id := 1


func _init(controller: BeastAIController) -> void:
	_controller = controller


## Queues [param ability] for [param actor]. Returns false if it cannot be ordered now.
func order(actor: BeastActor, ability: AbilityData, target: BeastActor) -> bool:
	if not AbilityRules.can_cast(actor.state, ability) or _casts.has(actor):
		return false
	if AbilityRules.needs_target(ability):
		if target == null or not target.state.is_alive() or target.state.team == actor.state.team:
			return false
	var new_order := Order.new()
	new_order.ability = ability
	new_order.target = target
	_orders[actor] = new_order
	return true


## True while the actor follows an ability order or winds up (its brain is paused).
func is_busy(actor: BeastActor) -> bool:
	return _orders.has(actor) or _casts.has(actor)


func is_casting(actor: BeastActor) -> bool:
	return _casts.has(actor)


## Seconds until the actor's wind-up resolves; 0 when it is not winding up.
func get_wind_up_left(actor: BeastActor) -> float:
	return (_casts[actor] as Cast).time_left if _casts.has(actor) else 0.0


func cancel_order(actor: BeastActor) -> void:
	_orders.erase(actor)


## Drops the order and interrupts a wind-up (the cooldown stays spent).
func interrupt(actor: BeastActor) -> void:
	_orders.erase(actor)
	if _casts.has(actor):
		_end_cast(actor, _casts[actor], false)


func _physics_process(delta: float) -> void:
	for actor: BeastActor in _orders.keys():
		_advance_order(actor, _orders[actor])
	for actor: BeastActor in _casts.keys():
		if _casts.has(actor):  # a knockback earlier in this frame may have interrupted it
			_advance_cast(actor, _casts[actor], delta)
	for shot in _shots.duplicate():
		_advance_shot(shot, delta)


func _advance_order(actor: BeastActor, current: Order) -> void:
	var ability := current.ability
	var target := current.target
	if not actor.state.is_alive() or (target != null and not target.state.is_alive()):
		_orders.erase(actor)
		return
	if actor.is_dashing():
		return
	if target != null:
		var distance := Perception.flat_distance(actor.global_position, target.global_position)
		if not AbilityRules.is_in_reach(ability, distance):
			if current.last_path_target.distance_to(target.global_position) > REPATH_DISTANCE:
				current.last_path_target = target.global_position
				actor.set_face_point(null)
				actor.move_to(target.global_position)
			return
	_orders.erase(actor)
	_start_cast(actor, ability, target)


func _start_cast(actor: BeastActor, ability: AbilityData, target: BeastActor) -> void:
	actor.stop()
	AbilityRules.start_cooldown(actor.state, ability)
	var cast := Cast.new()
	cast.ability = ability
	cast.target = target
	cast.origin = actor.global_position
	cast.aim = target.global_position if target != null else actor.global_position
	cast.time_left = ability.wind_up
	if target != null:
		actor.set_face_point(target.global_position)
	var dangerous := ability.effect != Effect.HEAL
	if dangerous and ability.wind_up > 0.0 and ability.shape in [Shape.CIRCLE, Shape.CONE]:
		_add_telegraph(actor, cast)
	_casts[actor] = cast


func _add_telegraph(actor: BeastActor, cast: Cast) -> void:
	var ability := cast.ability
	var team := actor.state.team
	if ability.shape == Shape.CONE:
		var direction := cast.aim - cast.origin
		cast.threat = Perception.ThreatView.new(
			_next_threat_id,
			cast.origin,
			ability.area_size,
			cast.time_left,
			team,
			actor.state.stats.dodge_reference,
			direction,
			ability.cone_angle
		)
		cast.telegraph = Telegraph.create(
			cast.origin, ability.area_size, actor.get_team_color(), direction, ability.cone_angle
		)
	else:
		var center := AbilityRules.area_center(ability, cast.origin, cast.aim)
		cast.threat = Perception.ThreatView.new(
			_next_threat_id,
			center,
			ability.area_size,
			cast.time_left,
			team,
			actor.state.stats.dodge_reference
		)
		cast.telegraph = Telegraph.create(center, ability.area_size, actor.get_team_color())
	_next_threat_id += 1
	_controller.threats.append(cast.threat)
	add_child(cast.telegraph)


func _advance_cast(actor: BeastActor, cast: Cast, delta: float) -> void:
	if not actor.state.is_alive():
		_end_cast(actor, cast, false)
		return
	cast.time_left -= delta
	if cast.threat != null:
		cast.threat.time_left = cast.time_left
	if cast.telegraph != null and cast.ability.wind_up > 0.0:
		cast.telegraph.set_progress(1.0 - cast.time_left / cast.ability.wind_up)
	if cast.time_left > 0.0:
		return
	_end_cast(actor, cast, true)
	_resolve(actor, cast)


func _end_cast(actor: BeastActor, cast: Cast, resolved: bool) -> void:
	_casts.erase(actor)
	if cast.threat != null:
		_controller.threats.erase(cast.threat)
	if cast.telegraph != null:
		if resolved:
			cast.telegraph.resolve()
		else:
			cast.telegraph.queue_free()


func _resolve(actor: BeastActor, cast: Cast) -> void:
	var ability := cast.ability
	actor.play_attack()
	if ability.effect == Effect.HEAL:
		_resolve_heal(actor, cast)
		return
	match ability.shape:
		Shape.SINGLE:
			_resolve_single(actor, cast)
		Shape.PROJECTILE:
			_launch(actor, cast)
		Shape.CONE, Shape.CIRCLE:
			for enemy in _living_enemies_of(actor):
				if AbilityRules.is_hit_by_area(
					ability, cast.origin, cast.aim, enemy.global_position
				):
					_hit(actor, enemy, ability, actor.global_position)
		Shape.DASH:
			_resolve_dash(actor, cast)
		Shape.SELF:
			AbilityRules.apply_to_self(ability, actor.state)


func _resolve_single(actor: BeastActor, cast: Cast) -> void:
	var target := cast.target
	if target == null or not target.state.is_alive():
		return
	var distance := Perception.flat_distance(actor.global_position, target.global_position)
	if distance <= cast.ability.reach + SINGLE_LEEWAY:
		_hit(actor, target, cast.ability, actor.global_position)


## A heal restores the caster and, for a CIRCLE, every living ally in the area. Heals have
## no telegraph, so the area is centred on where the caster stands now (it may have moved).
func _resolve_heal(actor: BeastActor, cast: Cast) -> void:
	var targets: Array[BeastActor] = [actor]
	if cast.ability.shape == Shape.CIRCLE:
		var here := actor.global_position
		for ally in _living_allies_of(actor):
			if AbilityRules.is_hit_by_area(cast.ability, here, here, ally.global_position):
				targets.append(ally)
	var states: Array[BeastState] = []
	for target in targets:
		states.append(target.state)
	var decay := _controller.get_config().heal_decay
	var restored := AbilityRules.resolve_heal(cast.ability, actor.state, states, decay)
	for i in targets.size():
		if restored[i] > 0:
			healed.emit(actor, targets[i], restored[i], cast.ability)


func _resolve_dash(actor: BeastActor, cast: Cast) -> void:
	var start := actor.global_position
	var aim := cast.target.global_position if is_instance_valid(cast.target) else cast.aim
	var offset := Vector3(aim.x - start.x, 0.0, aim.z - start.z)
	if offset.length_squared() < 0.0001:
		return
	var length := minf(cast.ability.reach, offset.length() + DASH_OVERSHOOT)
	var limit := _controller.arena_half_size - AbilityRules.ARENA_MARGIN
	var end := start + offset.normalized() * length
	end.x = clampf(end.x, -limit, limit)
	end.z = clampf(end.z, -limit, limit)
	for enemy in _living_enemies_of(actor):
		if AreaGeometry.near_segment(start, end, PATH_HIT_RADIUS, enemy.global_position):
			_hit(actor, enemy, cast.ability, start)
	actor.dash_to(end)


func _launch(actor: BeastActor, cast: Cast) -> void:
	var aim := cast.target.global_position if is_instance_valid(cast.target) else cast.aim
	var direction := Vector3(aim.x - actor.global_position.x, 0.0, aim.z - actor.global_position.z)
	if direction.length_squared() < 0.0001:
		return
	var shot := Shot.new()
	shot.caster = actor
	shot.ability = cast.ability
	shot.direction = direction.normalized()
	shot.node = _make_projectile(DamageTypeColors.for_ability(cast.ability))
	add_child(shot.node)
	shot.node.global_position = actor.global_position + Vector3.UP * PROJECTILE_HEIGHT
	_shots.append(shot)


func _advance_shot(shot: Shot, delta: float) -> void:
	var step := shot.ability.projectile_speed * delta
	var from := shot.node.global_position
	var to := from + shot.direction * step
	shot.travelled += step
	shot.node.global_position = to
	if is_instance_valid(shot.caster):
		for enemy in _living_enemies_of(shot.caster):
			if AreaGeometry.near_segment(from, to, PATH_HIT_RADIUS, enemy.global_position):
				# Pushed on along the shot's path, wherever its caster is by now.
				_hit(shot.caster, enemy, shot.ability, enemy.global_position - shot.direction)
				_remove_shot(shot)
				return
	if shot.travelled >= shot.ability.reach:
		_remove_shot(shot)


func _remove_shot(shot: Shot) -> void:
	_shots.erase(shot)
	shot.node.queue_free()


## [param push_from]: the point a KNOCKBACK pushes the target away from.
func _hit(
	attacker: BeastActor, target: BeastActor, ability: AbilityData, push_from: Vector3
) -> void:
	var result := AbilityRules.resolve_hit(
		ability, attacker.state, target.state, _controller.get_calculator()
	)
	hit.emit(attacker, target, result, ability)
	if ability.effect == Effect.KNOCKBACK and not result.evaded and target.state.is_alive():
		_controller.knock_back(push_from, target, ability.effect_magnitude)


func _living_enemies_of(actor: BeastActor) -> Array[BeastActor]:
	var enemies: Array[BeastActor] = []
	for other in _controller.get_actors():
		if (
			is_instance_valid(other)
			and other.state.team != actor.state.team
			and other.state.is_alive()
		):
			enemies.append(other)
	return enemies


func _living_allies_of(actor: BeastActor) -> Array[BeastActor]:
	var allies: Array[BeastActor] = []
	for other in _controller.get_actors():
		if (
			is_instance_valid(other)
			and other != actor
			and other.state.team == actor.state.team
			and other.state.is_alive()
		):
			allies.append(other)
	return allies


func _make_projectile(color: Color) -> Node3D:
	var mesh := SphereMesh.new()
	mesh.radius = PROJECTILE_RADIUS
	mesh.height = PROJECTILE_RADIUS * 2.0
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 2.0
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
