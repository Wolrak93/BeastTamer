class_name CombatRules
extends RefCounted
## Rules for autonomous basic attacks: reach, cooldown and stance attack rate.


static func can_basic_attack(attacker: BeastState, target: BeastState, distance: float) -> bool:
	if not attacker.is_alive() or target == null or not target.is_alive():
		return false
	var basic := attacker.species.basic_attack
	return distance <= basic.reach and attacker.cooldowns.is_ready(basic.id)


## Basic attack cooldown, scaled by the attacker's Speed (cooldown factor) and the stance's
## attack rate (Reckless shorter, Evasive longer).
static func basic_attack_cooldown(attacker: BeastState) -> float:
	var rate := maxf(attacker.stance.attack_rate_multiplier, 0.01)
	return attacker.species.basic_attack.cooldown * attacker.stats.cooldown_factor / rate


## Applies the basic attack: damage to [param target] and cooldown on [param attacker].
static func perform_basic_attack(
	attacker: BeastState, target: BeastState, calculator: DamageCalculator
) -> DamageCalculator.Result:
	var basic := attacker.species.basic_attack
	var result := calculator.calculate(basic, attacker, target)
	target.apply_damage(result.amount)
	attacker.cooldowns.start(basic.id, basic_attack_cooldown(attacker))
	return result
