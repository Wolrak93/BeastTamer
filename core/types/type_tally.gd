class_name TypeTally
extends RefCounted
## Spread of the type matrix (Combat model v2 spec §6.4) and how many abilities deal each damage
## type. tools/type_tally.gd prints it for the data files (./scripts/type_tally.ps1).


## vulnerable − resist − 2 · immune over [param creature_types]: how good [param damage_type] is
## as an attack. Arrays hold CreatureTypeData.
static func damage_type_score(damage_type: int, creature_types: Array) -> int:
	var score := 0
	for creature_type: CreatureTypeData in creature_types:
		match creature_type.get_relation(damage_type):
			CreatureTypeData.Relation.VULNERABLE:
				score += 1
			CreatureTypeData.Relation.RESIST:
				score -= 1
			CreatureTypeData.Relation.IMMUNE:
				score -= 2
	return score


## resist + 2 · immune − vulnerable over every damage type: how sturdy [param creature_type] is.
static func creature_type_score(creature_type: CreatureTypeData) -> int:
	var score := 0
	for damage_type in DamageType.all():
		score -= damage_type_score(damage_type, [creature_type])
	return score


## Damage type -> number of [param abilities] (AbilityData) that deal it. An ability with two damage
## types counts for both; abilities with the same id count once.
static func ability_counts(abilities: Array) -> Dictionary:
	var counts := {}
	var seen := {}
	for ability: AbilityData in abilities:
		if seen.has(ability.id):
			continue
		seen[ability.id] = true
		for damage_type in ability.damage_types:
			counts[damage_type] = counts.get(damage_type, 0) + 1
	return counts


## Two text tables, best score first: damage types (score, abilities) and creature types (score).
static func report(creature_types: Array, abilities: Array) -> String:
	var lines: Array[String] = ["%-14s %6s %10s" % ["Damage type", "Score", "Abilities"]]
	var counts := ability_counts(abilities)
	var damage_types := DamageType.all()
	damage_types.sort_custom(
		func(a: int, b: int) -> bool:
			return damage_type_score(a, creature_types) > damage_type_score(b, creature_types)
	)
	for damage_type in damage_types:
		var row := [
			DamageType.display_name(damage_type),
			damage_type_score(damage_type, creature_types),
			counts.get(damage_type, 0),
		]
		lines.append("%-14s %+6d %10d" % row)
	lines.append("")
	lines.append("%-14s %6s" % ["Creature type", "Score"])
	var sorted := creature_types.duplicate()
	sorted.sort_custom(
		func(a: CreatureTypeData, b: CreatureTypeData) -> bool:
			return creature_type_score(a) > creature_type_score(b)
	)
	for creature_type: CreatureTypeData in sorted:
		lines.append("%-14s %+6d" % [creature_type.id, creature_type_score(creature_type)])
	return "\n".join(lines)
