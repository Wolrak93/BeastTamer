class_name TypeChart
extends RefCounted
## Computes the type multiplier of an attack (design spec §2.3):
##
##   defense  = product of mod(damage_type, creature_type) over all attack damage types
##              and all defender creature types
##   affinity = config.affinity if any attacker creature type has affinity to any attack
##              damage type, else 1.0 (applied at most once)
##   result   = 0 if defense == 0 (any immunity), else clamp(defense * affinity)

var _config: TypeConfig


func _init(config: TypeConfig) -> void:
	_config = config


## [param attack_types]: DamageType.Type values of the attack (1–2).
## [param attacker_types] / [param defender_types]: CreatureTypeData of each beast (0–2).
func get_multiplier(attack_types: Array, attacker_types: Array, defender_types: Array) -> float:
	var defense := get_defense_multiplier(attack_types, defender_types)
	if is_zero_approx(defense):
		return 0.0
	var total := defense * get_affinity_multiplier(attack_types, attacker_types)
	return clampf(total, _config.clamp_min, _config.clamp_max)


## Product of all defender relations, without affinity or clamping.
func get_defense_multiplier(attack_types: Array, defender_types: Array) -> float:
	var result := 1.0
	for damage_type in attack_types:
		for creature_type: CreatureTypeData in defender_types:
			result *= _relation_factor(creature_type.get_relation(damage_type))
	return result


## Affinity bonus of the attacker for this attack (applied at most once).
func get_affinity_multiplier(attack_types: Array, attacker_types: Array) -> float:
	for creature_type: CreatureTypeData in attacker_types:
		for damage_type in attack_types:
			if creature_type.has_affinity(damage_type):
				return _config.affinity
	return 1.0


func _relation_factor(relation: CreatureTypeData.Relation) -> float:
	match relation:
		CreatureTypeData.Relation.VULNERABLE:
			return _config.vulnerable
		CreatureTypeData.Relation.RESIST:
			return _config.resist
		CreatureTypeData.Relation.IMMUNE:
			return _config.immune
	return 1.0
