class_name BeastState
extends RefCounted
## Runtime state of one beast in battle: HP, cooldowns, status effects, damage modifiers,
## and the persistent orders it follows (stance, target priority).
## Pure logic; the battle layer (BeastActor) wraps it and emits signals.

const Effect = AbilityData.Effect

var species: BeastSpeciesData
var team: int
var max_hp: float
var hp: float
## Computed battle stats (level, nine values, level factor).
var stats: StatBlock
var cooldowns := CooldownTracker.new()
## Active stance (persistent order). Change it via [method set_stance].
var stance: StanceData = StanceData.new()
## Persistent targeting order.
var target_priority := TargetPriority.new()
## Enemy this beast is currently fighting (set by its brain; read by allies and guards).
var current_target: BeastState
## Heals this beast has cast in this battle; each one is weaker (CombatConfig.heal_decay).
var heals_cast := 0

# Effect -> { "remaining": float, "magnitude": float, "source": BeastState }
var _statuses: Dictionary = {}
# Set from outside, e.g. by the active stance (Reckless: dealt 1.2 / taken 1.15).
var _external_dealt := 1.0
var _external_taken := 1.0
var _invulnerable_time := 0.0


## [param stat_block]: the beast's battle stats, e.g. StatBlock.compute(species, level, config).
func _init(species_data: BeastSpeciesData, team_id: int, stat_block: StatBlock) -> void:
	species = species_data
	team = team_id
	stats = stat_block
	max_hp = stat_block.get_value(Stat.Type.HP)
	hp = max_hp


func is_alive() -> bool:
	return hp > 0.0


## Switches the stance and applies its damage modifiers.
func set_stance(new_stance: StanceData) -> void:
	stance = new_stance
	set_external_modifiers(new_stance.damage_dealt_multiplier, new_stance.damage_taken_multiplier)


## Reduces HP and returns the damage actually applied (capped at remaining HP).
## A training dummy takes all of it and refills to max HP instead of dying.
func apply_damage(amount: int) -> int:
	if amount <= 0 or not is_alive():
		return 0
	if species.training_dummy:
		hp -= amount
		if hp <= 0.0:
			hp = max_hp
		return amount
	var applied := mini(amount, ceili(hp))
	hp = maxf(hp - amount, 0.0)
	return applied


## Restores up to [param amount] HP (capped at max HP) and returns the HP actually restored.
## Dead beasts are not healed.
func heal(amount: int) -> int:
	if amount <= 0 or not is_alive():
		return 0
	var before := hp
	hp = minf(hp + amount, max_hp)
	return roundi(hp - before)


## Advances cooldowns and status effect timers.
func tick(delta: float) -> void:
	cooldowns.tick(delta)
	_invulnerable_time = maxf(_invulnerable_time - delta, 0.0)
	for effect in _statuses.keys():
		var status: Dictionary = _statuses[effect]
		status.remaining -= delta
		if status.remaining <= 0.0:
			_statuses.erase(effect)


## Adds a status effect. Re-applying keeps the longer remaining duration and the newer
## magnitude/source.
func add_status(
	effect: Effect, duration: float, magnitude: float = 0.0, source: BeastState = null
) -> void:
	if effect == Effect.NONE or duration <= 0.0:
		return
	var remaining := duration
	if _statuses.has(effect):
		remaining = maxf(remaining, _statuses[effect].remaining)
	_statuses[effect] = {"remaining": remaining, "magnitude": magnitude, "source": source}


func has_status(effect: Effect) -> bool:
	return _statuses.has(effect)


func is_immobilized() -> bool:
	return has_status(Effect.IMMOBILIZE)


## The beast that taunted this one, or null.
func get_taunt_source() -> BeastState:
	if not has_status(Effect.TAUNT):
		return null
	return _statuses[Effect.TAUNT].source


## Makes the beast unhittable for [param duration] seconds (dodge dash). Keeps a longer window.
func make_invulnerable(duration: float) -> void:
	_invulnerable_time = maxf(_invulnerable_time, duration)


func is_invulnerable() -> bool:
	return _invulnerable_time > 0.0


func set_external_modifiers(damage_dealt: float, damage_taken: float) -> void:
	_external_dealt = damage_dealt
	_external_taken = damage_taken


func get_damage_dealt_multiplier() -> float:
	return _external_dealt * (1.0 + _status_magnitude(Effect.BUFF))


func get_damage_taken_multiplier() -> float:
	var shield := 1.0 - _status_magnitude(Effect.SHIELD)
	var weaken := 1.0 + _status_magnitude(Effect.WEAKEN)
	return maxf(_external_taken * shield * weaken, 0.0)


## Move speed factor from SLOW (0.6 = 40 % slower). Dashes ignore it.
func get_move_speed_multiplier() -> float:
	return maxf(1.0 - _status_magnitude(Effect.SLOW), 0.0)


func _status_magnitude(effect: Effect) -> float:
	if not _statuses.has(effect):
		return 0.0
	return _statuses[effect].magnitude
