class_name TrainerBrain
extends RefCounted
## Decisions of an AI trainer: which orders it gives its beasts (TODO §8). Pure logic: it
## gets one Perception per own beast and returns orders; EnemyCommander carries them out
## through a Commander after the profile's reaction delay, like a player would.
##
## Per living beast, in this order:
## 1. "Dodge now!" when it stands in an enemy telegraph (rolled once per telegraph, with
##    the profile's dodge chance). A dodging beast gets no further orders this decision.
## 2. Stance by role and HP (if the profile manages stances).
## 3. Focus target: best type matchup for its basic attack, wounded enemies preferred
##    (if the profile uses focus fire). Switches only to a clearly better target.
## 4. A special, unless the beast is busy with one: every useful option is scored
##    (expected damage on every enemy hit + value of its effect; heals by the HP they would
##    restore). The best one is taken with the profile's decision quality, otherwise a
##    random useful one.

const Shape = AbilityData.Shape
const Effect = AbilityData.Effect
## Basic attacks reaching further than this make a beast "ranged" (ranged stance).
const RANGED_REACH := 4.0
## Specials may be ordered on enemies this far outside their reach; the beast walks in.
const APPROACH_ALLOWANCE := 2.0
## Value of control effects (immobilize, taunt) per second of duration and enemy hit.
const CONTROL_SCORE_PER_SECOND := 4.0
## Value of self effects (shield, buff) per second of duration and point of magnitude.
const SELF_SCORE_SCALE := 10.0
## A shield is worth it at or below this HP fraction even without visible danger.
const SHIELD_HP_FRACTION := 0.6
## Meters beyond its basic reach at which a beast still counts as engaged with its target.
const ENGAGE_SLACK := 1.0
## A new focus target must score this many times better than the current one.
const FOCUS_SWITCH_MARGIN := 1.25
## Heals are worth it only once the caster (or an ally in the area) misses at least this
## share of its max HP.
const HEAL_MISSING_FRACTION := 0.3
## Slow is valued like control per second, times its magnitude; this many times more
## against targets that try to get away (ranged or kiting), which a slow keeps close.
const SLOW_CHASE_BONUS := 2.0
## Stances in which a beast keeps away from its enemies.
const KITING_STANCES: Array[StringName] = [&"keep_distance", &"evasive"]
## Value of knocking back a beast that is winding up a special (the wind-up is cancelled), if
## the knockback can land before the wind-up resolves.
const KNOCKBACK_INTERRUPT_SCORE := 30.0
## Value per meter of pushing a melee attacker away from a ranged caster.
const KNOCKBACK_SCORE_PER_METER := 3.0
## Value of weaken per second of duration and point of magnitude.
const WEAKEN_SCORE_SCALE := 10.0
## Weaken is worth this many times more on the caster's focus target.
const WEAKEN_FOCUS_BONUS := 2.0

var _profile: TrainerProfile
var _calculator: DamageCalculator
var _stances: Dictionary  # StringName -> StanceData
var _heal_decay: float
var _rng := RandomNumberGenerator.new()
var _dodge_rolls: Dictionary = {}  # threat id -> { beast instance id -> bool }


## [param stances]: StanceData by id, for the stance ids named in [param profile].
## [param heal_decay]: CombatConfig.heal_decay, so the brain sees heals fade.
func _init(
	profile: TrainerProfile,
	calculator: DamageCalculator,
	stances: Dictionary,
	heal_decay: float,
	rng_seed: int = -1,
) -> void:
	_profile = profile
	_calculator = calculator
	_stances = stances
	_heal_decay = heal_decay
	if rng_seed >= 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()


## [param team]: one Perception per own beast. [param busy]: beasts that already follow
## a special ability order (they get no new special).
func decide(team: Array[Perception], busy: Array[BeastState]) -> Array[TrainerOrder]:
	var orders: Array[TrainerOrder] = []
	_forget_old_threats(team)
	for p in team:
		var me := p.me.state
		if not me.is_alive():
			continue
		var dodge := _decide_dodge(p)
		if dodge != null:
			orders.append(dodge)
			continue
		if _profile.manage_stances:
			_append(orders, _decide_stance(p))
		if _profile.focus_fire:
			_append(orders, _decide_focus(p))
		if not busy.has(me):
			_append(orders, _decide_special(p))
	return orders


func _append(orders: Array[TrainerOrder], order: TrainerOrder) -> void:
	if order != null:
		orders.append(order)


# --- dodge now ----------------------------------------------------------------


func _decide_dodge(p: Perception) -> TrainerOrder:
	var me := p.me.state
	if me.is_invulnerable() or not me.cooldowns.is_ready(BeastBrain.DODGE_NOW_COOLDOWN_KEY):
		return null
	for threat in p.threats:
		if threat.source_team == me.team or not threat.covers(p.me.position):
			continue
		if not _dodge_rolls.has(threat.id):
			_dodge_rolls[threat.id] = {}
		var rolls: Dictionary = _dodge_rolls[threat.id]
		var beast_id := me.get_instance_id()
		if not rolls.has(beast_id):
			rolls[beast_id] = _rng.randf() < _profile.dodge_chance
		if rolls[beast_id]:
			return TrainerOrder.dodge(me)
	return null


func _forget_old_threats(team: Array[Perception]) -> void:
	var current := {}
	for p in team:
		for threat in p.threats:
			current[threat.id] = true
	for threat_id: int in _dodge_rolls.keys():
		if not current.has(threat_id):
			_dodge_rolls.erase(threat_id)


# --- stance and focus ---------------------------------------------------------


func _decide_stance(p: Perception) -> TrainerOrder:
	var me := p.me.state
	var wanted := _profile.melee_stance
	if me.hp / me.max_hp <= _profile.low_hp_fraction:
		wanted = _profile.low_hp_stance
	elif me.species.basic_attack.reach > RANGED_REACH:
		wanted = _profile.ranged_stance
	if me.stance.id == wanted or not _stances.has(wanted):
		return null
	return TrainerOrder.stance_change(me, _stances[wanted])


func _decide_focus(p: Perception) -> TrainerOrder:
	var me := p.me.state
	var best: BeastState = null
	var best_score := 0.0
	for enemy in p.enemies:
		if not enemy.state.is_alive():
			continue
		var score := _focus_score(me, enemy.state)
		if score > best_score:
			best = enemy.state
			best_score = score
	var current := _current_focus(me)
	if best == null or best == current:
		return null
	if current != null and best_score < _focus_score(me, current) * FOCUS_SWITCH_MARGIN:
		return null
	return TrainerOrder.focus(me, best)


## Type matchup of the basic attack, doubled for an enemy close to death.
func _focus_score(me: BeastState, enemy: BeastState) -> float:
	var multiplier := _calculator.calculate(me.species.basic_attack, me, enemy).type_multiplier
	return multiplier * (2.0 - enemy.hp / enemy.max_hp)


func _current_focus(me: BeastState) -> BeastState:
	if me.target_priority.mode != TargetPriority.Mode.ORDERED:
		return null
	for target in me.target_priority.ordered:
		if target != null and target.is_alive():
			return target
	return null


# --- specials -----------------------------------------------------------------


func _decide_special(p: Perception) -> TrainerOrder:
	if _rng.randf() >= _profile.special_chance:
		return null
	var options: Array[Array] = []  # [score, slot, target or null]
	var specials := p.me.state.species.specials
	for slot in specials.size():
		if AbilityRules.can_cast(p.me.state, specials[slot]):
			_collect_options(p, slot, specials[slot], options)
	if options.is_empty():
		return null
	var choice: Array = options[_rng.randi_range(0, options.size() - 1)]
	if _rng.randf() < _profile.decision_quality:
		for option in options:
			if option[0] > choice[0]:
				choice = option
	return TrainerOrder.ability(p.me.state, choice[1], choice[2])


func _collect_options(
	p: Perception, slot: int, ability: AbilityData, options: Array[Array]
) -> void:
	if ability.effect == Effect.HEAL:
		_add_option(options, _heal_score(p, ability), slot, null)
		return
	if ability.shape == Shape.SELF:
		_add_option(options, _self_score(p, ability), slot, null)
		return
	if not AbilityRules.needs_target(ability):
		_add_option(options, _area_score(p, ability, p.me.position), slot, null)
		return
	for enemy in p.enemies:
		if not enemy.state.is_alive():
			continue
		var distance := maxf(p.distance_to(enemy) - APPROACH_ALLOWANCE, 0.0)
		if not AbilityRules.is_in_reach(ability, distance):
			continue
		var score := _hit_value(p, enemy, ability)
		if ability.shape == Shape.CIRCLE or ability.shape == Shape.CONE:
			score = _area_score(p, ability, enemy.position)
		_add_option(options, score, slot, enemy.state)


func _add_option(options: Array[Array], score: float, slot: int, target: BeastState) -> void:
	if score > 0.0:
		options.append([score, slot, target])


## Summed value against every living enemy inside the area aimed at [param aim].
func _area_score(p: Perception, ability: AbilityData, aim: Vector3) -> float:
	var score := 0.0
	for enemy in p.enemies:
		if not enemy.state.is_alive():
			continue
		if AbilityRules.is_hit_by_area(ability, p.me.position, aim, enemy.position):
			score += _hit_value(p, enemy, ability)
	return score


## Expected damage (type matchup, stats, shields) plus the value of the ability's effect.
func _hit_value(p: Perception, enemy: Perception.BeastView, ability: AbilityData) -> float:
	var damage := float(_calculator.calculate(ability, p.me.state, enemy.state).amount)
	return damage + _effect_value(p, enemy, ability)


## What the effect of [param ability] is worth on [param enemy]. Slow and weaken are worth
## nothing on a target that already has them.
func _effect_value(p: Perception, enemy: Perception.BeastView, ability: AbilityData) -> float:
	var target := enemy.state
	var strength := ability.effect_duration * ability.effect_magnitude
	var value := 0.0
	match ability.effect:
		Effect.IMMOBILIZE, Effect.TAUNT:
			value = ability.effect_duration * CONTROL_SCORE_PER_SECOND
		Effect.SLOW:
			if not target.has_status(Effect.SLOW):
				value = strength * CONTROL_SCORE_PER_SECOND
				if _keeps_away(target):
					value *= SLOW_CHASE_BONUS
		Effect.WEAKEN:
			if not target.has_status(Effect.WEAKEN):
				value = strength * WEAKEN_SCORE_SCALE
				if target == _focus_target(p.me.state):
					value *= WEAKEN_FOCUS_BONUS
		Effect.KNOCKBACK:
			value = _knockback_value(p, enemy, ability)
	return value


## A knockback cancels a wind-up, but only if it can land in time. The order takes effect after
## the trainer's reaction delay, then the caster winds up itself. Walking into reach and
## projectile flight are not counted. A ranged caster also gains room by pushing a melee
## attacker away.
func _knockback_value(p: Perception, enemy: Perception.BeastView, ability: AbilityData) -> float:
	var value := 0.0
	if enemy.wind_up_left > _profile.reaction_delay + ability.wind_up:
		value += KNOCKBACK_INTERRUPT_SCORE
	var enemy_reach := enemy.state.species.basic_attack.reach
	var i_am_ranged := p.me.state.species.basic_attack.reach > RANGED_REACH
	var enemy_is_close := p.distance_to(enemy) <= enemy_reach + ENGAGE_SLACK
	if i_am_ranged and enemy_reach <= RANGED_REACH and enemy_is_close:
		value += ability.effect_magnitude * KNOCKBACK_SCORE_PER_METER
	return value


## Ranged beasts and beasts in a kiting stance try to keep their distance.
func _keeps_away(target: BeastState) -> bool:
	var ranged := target.species.basic_attack.reach > RANGED_REACH
	return ranged or target.stance.id in KITING_STANCES


## The caster's focus target: the trainer's ordered focus, else what it attacks now.
func _focus_target(me: BeastState) -> BeastState:
	var focus := _current_focus(me)
	return focus if focus != null else me.current_target


## Shield: when hurt or attacked. Buff: when fighting its target. Never while active.
func _self_score(p: Perception, ability: AbilityData) -> float:
	var me := p.me.state
	if me.has_status(ability.effect):
		return 0.0
	var worth := false
	match ability.effect:
		Effect.SHIELD:
			worth = me.hp / me.max_hp <= SHIELD_HP_FRACTION or _is_under_attack(p)
		Effect.BUFF:
			worth = _is_engaged(p)
	if not worth:
		return 0.0
	return ability.effect_duration * ability.effect_magnitude * SELF_SCORE_SCALE


## Heal: the HP it would restore (no more than is missing) on the caster and, for an area
## heal, on the living allies inside it. 0 unless one of them misses at least
## HEAL_MISSING_FRACTION of its max HP.
func _heal_score(p: Perception, ability: AbilityData) -> float:
	var me := p.me.state
	var targets: Array[BeastState] = [me]
	if ability.shape == Shape.CIRCLE:
		for ally in p.allies:
			var here := p.me.position
			var inside := AbilityRules.is_hit_by_area(ability, here, here, ally.position)
			if inside and ally.state.is_alive():
				targets.append(ally.state)
	var restored := 0.0
	var needed := false
	for target in targets:
		var missing := target.max_hp - target.hp
		needed = needed or missing >= target.max_hp * HEAL_MISSING_FRACTION
		restored += minf(AbilityRules.heal_amount(ability, me, target, _heal_decay), missing)
	return restored if needed else 0.0


func _is_under_attack(p: Perception) -> bool:
	for threat in p.threats:
		if threat.source_team != p.me.state.team and threat.covers(p.me.position):
			return true
	for enemy in p.enemies:
		var state := enemy.state
		if not state.is_alive() or state.current_target != p.me.state:
			continue
		if p.distance_to(enemy) <= state.species.basic_attack.reach + ENGAGE_SLACK:
			return true
	return false


func _is_engaged(p: Perception) -> bool:
	var target := p.me.state.current_target
	if target == null or not target.is_alive():
		return false
	var view := p.find(target)
	var reach := p.me.state.species.basic_attack.reach + ENGAGE_SLACK
	return view != null and p.distance_to(view) <= reach
