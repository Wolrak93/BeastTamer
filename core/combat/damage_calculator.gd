class_name DamageCalculator
extends RefCounted
## Computes damage of an ability hit (Combat model v2 spec §4.1):
##
##   raw = power * (attacker Strength / defender Toughness) * attacker level factor
##         * type_multiplier * attacker damage-dealt multiplier * defender damage-taken multiplier
##   amount = 0 if raw <= 0, else max(1, round(raw)); 0 and evaded if the defender is invulnerable
##
## Until attack categories exist, every hit uses Strength vs Toughness.


## Outcome of one hit. [member type_multiplier] lets the UI show "super effective" etc.
class Result:
	extends RefCounted
	var amount: int = 0
	var type_multiplier: float = 1.0
	## The defender dodged (invulnerable): no damage, no effect.
	var evaded: bool = false


var _type_chart: TypeChart


func _init(type_chart: TypeChart) -> void:
	_type_chart = type_chart


func calculate(ability: AbilityData, attacker: BeastState, defender: BeastState) -> Result:
	var result := Result.new()
	result.type_multiplier = _type_chart.get_multiplier(
		ability.damage_types, attacker.species.creature_types, defender.species.creature_types
	)
	if defender.is_invulnerable():
		result.evaded = true
		return result
	if not ability.is_damaging():
		return result

	var raw := (
		ability.power
		* _stat_ratio(attacker, defender)
		* attacker.stats.level_factor
		* result.type_multiplier
		* attacker.get_damage_dealt_multiplier()
		* defender.get_damage_taken_multiplier()
	)
	if raw > 0.0:
		result.amount = maxi(1, roundi(raw))
	return result


static func _stat_ratio(attacker: BeastState, defender: BeastState) -> float:
	var attack := float(attacker.stats.get_value(Stat.Type.STRENGTH))
	return attack / defender.stats.get_value(Stat.Type.TOUGHNESS)
