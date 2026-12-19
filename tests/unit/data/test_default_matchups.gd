extends GutTest
## Every default matchup can end: each roster species can damage each roster species, mirror
## included, with its basic attack or its default loadout. Immunities must never make a fight
## unwinnable for both sides (Charged is immune to Lightning, Combat model v2 spec §6.2).

const TYPE_CONFIG_PATH := "res://data/type_config.tres"


func test_every_species_can_damage_every_species_with_its_default_loadout() -> void:
	var chart := TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig)
	var roster := Roster.load_species()
	assert_gt(roster.size(), 0)
	for attacker in roster:
		var attacks: Array[AbilityData] = [attacker.basic_attack]
		attacks.append_array(attacker.specials)
		for defender in roster:
			var best := 0.0
			for ability in attacks:
				if not ability.is_damaging():
					continue
				var mult := chart.get_multiplier(
					ability.damage_types, attacker.creature_types, defender.creature_types
				)
				best = maxf(best, mult)
			assert_gt(best, 0.0, "%s cannot damage %s" % [attacker.id, defender.id])
