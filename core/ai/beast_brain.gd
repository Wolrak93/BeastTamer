class_name BeastBrain
extends RefCounted
## Autonomous decision-making of one beast (design spec §3). Pure logic: Perception in,
## Intent out. Priority rules parameterised by the beast's stance:
##
##   1. dodge a telegraphed attack that covers it (one Reflex roll per threat,
##      Combat model v2 spec §3.5)
##   2. choose a target (taunt > attacker of protected ally > TargetPriority)
##   3. basic attack if the target is in reach and the attack is ready
##   4. otherwise move to the distance band the stance asks for
##
## Specials are never chosen here — they fire only on player/commander orders.

const DODGE_COOLDOWN_KEY := &"dodge"
## Cooldown key of the commander's "Dodge now!" order (separate from autonomous dodges).
const DODGE_NOW_COOLDOWN_KEY := &"dodge_now"
const MAX_DODGE_CHANCE := 0.95
## Extra meters beyond the threat radius a dodge aims for.
const DODGE_MARGIN := 1.0
## Center-to-center distance considered "melee" (body radii are ~0.5 m).
const MELEE_DISTANCE := 1.2
## Stay slightly inside the attack reach to avoid edge jitter.
const REACH_SAFETY := 0.95
const DESIRED_REACH_FRACTION := 0.8
const KEEP_AWAY_SLACK := 1.5
const ESCAPE_ANGLES_DEG: Array[float] = [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]

var _rng := RandomNumberGenerator.new()
var _dodge_rolls: Dictionary = {}  # threat id -> bool (roll result, made once per threat)


## Pass a seed >= 0 for deterministic behaviour (tests, replays).
func _init(rng_seed: int = -1) -> void:
	if rng_seed >= 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()


func decide(p: Perception) -> Intent:
	var me := p.me.state
	if not me.is_alive():
		me.current_target = null
		return Intent.idle()

	var dodge := _decide_dodge(p)
	if dodge != null:
		return dodge

	var target := _choose_target(p)
	me.current_target = target
	var target_view := p.find(target) if target != null else null
	if target_view == null:
		return Intent.idle()

	var guard_return := _guard_leash(p)
	if guard_return != null:
		guard_return.target = target
		return guard_return

	var distance := p.distance_to(target_view)
	if CombatRules.can_basic_attack(me, target, distance):
		return Intent.attack(target)
	return _position_for(p, target_view, distance)


# --- dodging ---------------------------------------------------------------------


func _decide_dodge(p: Perception) -> Intent:
	var me := p.me.state
	var current_ids := {}
	for threat in p.threats:
		current_ids[threat.id] = true
	for id in _dodge_rolls.keys():
		if not current_ids.has(id):
			_dodge_rolls.erase(id)

	if not me.cooldowns.is_ready(DODGE_COOLDOWN_KEY):
		return null
	for threat in p.threats:
		if threat.source_team == me.team or not threat.covers(p.me.position):
			continue
		if not _dodge_rolls.has(threat.id):
			var reflex := me.stats.get_value(Stat.Type.REFLEX)
			var base_chance := StatFormula.dodge_chance(reflex, threat.source_dodge_reference)
			var chance := clampf(
				base_chance * me.stance.dodge_chance_multiplier, 0.0, MAX_DODGE_CHANCE
			)
			_dodge_rolls[threat.id] = _rng.randf() < chance
		if _dodge_rolls[threat.id]:
			var away := _flat(p.me.position - threat.center)
			if away.length_squared() < 0.0001:
				away = Vector3.RIGHT
			return Intent.dodge(_escape_threat_point(p, threat))
	return null


## Where a "Dodge now!" order dashes: out of an enemy telegraph covering the beast, else
## [param distance] meters away from the nearest living enemy (sidestepping walls).
static func manual_dodge_point(p: Perception, distance: float) -> Vector3:
	for threat in p.threats:
		if threat.source_team != p.me.state.team and threat.covers(p.me.position):
			return _escape_threat_point(p, threat)
	var enemy := p.nearest_living_enemy()
	var away := Vector3.RIGHT
	if enemy != null:
		away = _flat(p.me.position - enemy.position)
		if away.length_squared() < 0.0001:
			away = Vector3.RIGHT
	return escape_point(p, p.me.position, away.normalized(), distance, distance * 0.5)


static func _escape_threat_point(p: Perception, threat: Perception.ThreatView) -> Vector3:
	var away := _flat(p.me.position - threat.center)
	if away.length_squared() < 0.0001:
		away = Vector3.RIGHT
	return escape_point(
		p, threat.center, away.normalized(), threat.radius + DODGE_MARGIN, threat.radius
	)


# --- targeting ---------------------------------------------------------------------


func _choose_target(p: Perception) -> BeastState:
	var me := p.me.state
	var taunter := me.get_taunt_source()
	if taunter == null or not taunter.is_alive():
		if me.stance.movement_mode == StanceData.MovementMode.GUARD:
			var attacker := _nearest_attacker_of_ally(p)
			if attacker != null:
				return attacker
	return me.target_priority.resolve(p)


func _nearest_attacker_of_ally(p: Perception) -> BeastState:
	var ally := p.nearest_living_ally()
	if ally == null:
		return null
	var best: BeastState = null
	var best_distance := INF
	for enemy in p.enemies:
		if enemy.state.is_alive() and enemy.state.current_target == ally.state:
			var d := p.distance_to(enemy)
			if d < best_distance:
				best_distance = d
				best = enemy.state
	return best


# --- positioning --------------------------------------------------------------------


## GUARD: if too far from the protected ally, go back to it first.
func _guard_leash(p: Perception) -> Intent:
	var stance := p.me.state.stance
	if stance.movement_mode != StanceData.MovementMode.GUARD:
		return null
	var ally := p.nearest_living_ally()
	if ally == null or p.distance_to(ally) <= stance.guard_radius:
		return null
	var back := _flat(p.me.position - ally.position).normalized()
	return Intent.move_to(p.clamp_to_arena(ally.position + back * stance.guard_radius * 0.5))


func _position_for(p: Perception, target: Perception.BeastView, distance: float) -> Intent:
	var me := p.me.state
	var stance := me.stance
	var reach := me.species.basic_attack.reach
	var min_distance := 0.0
	var max_distance := reach * REACH_SAFETY
	var desired := reach * DESIRED_REACH_FRACTION

	match stance.movement_mode:
		StanceData.MovementMode.CLOSE_IN:
			desired = minf(MELEE_DISTANCE, desired)
			max_distance = desired + 0.3
		StanceData.MovementMode.KEEP_AWAY:
			min_distance = stance.keep_away_distance
			desired = maxf(min_distance + 0.75, reach * DESIRED_REACH_FRACTION)
			max_distance = maxf(desired + KEEP_AWAY_SLACK, reach * REACH_SAFETY)

	if distance >= min_distance and distance <= max_distance:
		return Intent.idle(target.state)

	var from_target := _flat(p.me.position - target.position)
	if from_target.length_squared() < 0.0001:
		from_target = Vector3.BACK
	var point := escape_point(p, target.position, from_target.normalized(), desired, min_distance)
	if stance.movement_mode == StanceData.MovementMode.GUARD:
		point = _within_guard_radius(p, point)
	return Intent.move_to(point, target.state)


func _within_guard_radius(p: Perception, point: Vector3) -> Vector3:
	var ally := p.nearest_living_ally()
	if ally == null:
		return point
	var offset := _flat(point - ally.position)
	var radius := p.me.state.stance.guard_radius
	if offset.length() <= radius:
		return point
	return ally.position + offset.normalized() * radius


## Point at [param distance] from [param origin] in [param direction], kept inside the arena.
## If the wall cuts it short of [param min_distance], tries rotated directions (sidestep).
static func escape_point(
	p: Perception, origin: Vector3, direction: Vector3, distance: float, min_distance: float
) -> Vector3:
	var best := p.clamp_to_arena(origin + direction * distance)
	var best_distance := _flat(best - origin).length()
	for angle in ESCAPE_ANGLES_DEG:
		var rotated := direction.rotated(Vector3.UP, deg_to_rad(angle))
		var point := p.clamp_to_arena(origin + rotated * distance)
		var reached := _flat(point - origin).length()
		if reached >= min_distance:
			return point
		if reached > best_distance:
			best = point
			best_distance = reached
	return best


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
