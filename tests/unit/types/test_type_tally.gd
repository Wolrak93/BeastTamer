extends GutTest
## Tests for TypeTally: the spread of the type matrix (Combat model v2 spec §6.4).

const D = DamageType.Type


func _type(
	id: StringName, resist: Array = [], vulnerable: Array = [], immune: Array = []
) -> CreatureTypeData:
	var creature_type := CreatureTypeData.new()
	creature_type.id = id
	creature_type.resistances.assign(resist)
	creature_type.vulnerabilities.assign(vulnerable)
	creature_type.immunities.assign(immune)
	return creature_type


func _ability(id: StringName, damage_types: Array) -> AbilityData:
	var ability := AbilityData.new()
	ability.id = id
	ability.damage_types.assign(damage_types)
	return ability


func test_damage_type_score_counts_vulnerable_minus_resist_minus_twice_immune() -> void:
	var types := [
		_type(&"a", [D.FIRE]),
		_type(&"b", [], [D.FIRE]),
		_type(&"c", [], [D.FIRE]),
		_type(&"d", [], [], [D.FIRE]),
	]
	assert_eq(TypeTally.damage_type_score(D.FIRE, types), 2 - 1 - 2)
	assert_eq(TypeTally.damage_type_score(D.COLD, types), 0)


func test_creature_type_score_counts_resist_plus_twice_immune_minus_vulnerable() -> void:
	var sturdy := _type(&"sturdy", [D.FIRE, D.COLD], [D.SONIC], [D.POISON])
	assert_eq(TypeTally.creature_type_score(sturdy), 2 + 2 - 1)


func test_immunity_wins_over_a_listed_resistance() -> void:
	var odd := _type(&"odd", [D.POISON], [], [D.POISON])
	assert_eq(TypeTally.creature_type_score(odd), 2, "counted once, as immune")


func test_ability_counts_per_damage_type() -> void:
	var abilities := [
		_ability(&"slam", [D.BLUDGEONING, D.WATER]),
		_ability(&"jet", [D.WATER]),
		_ability(&"jet", [D.WATER]),
		_ability(&"taunt", []),
	]
	var counts := TypeTally.ability_counts(abilities)
	assert_eq(counts, {D.BLUDGEONING: 1, D.WATER: 2}, "same id counts once, no type no count")


func test_report_lists_every_damage_type_and_creature_type() -> void:
	var report := TypeTally.report(
		[_type(&"rock", [D.SLASHING], [D.WATER])], [_ability(&"jet", [D.WATER])]
	)
	for damage_type in DamageType.all():
		assert_string_contains(report, DamageType.display_name(damage_type))
	assert_string_contains(report, "rock")
	assert_string_contains(report, "Abilities")
