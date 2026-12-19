extends GutTest
## Tests for BeastInfo: the stats text of the team select info box (Combat model v2 spec §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _stats() -> StatBlock:
	var values: Array[int] = [393, 145, 129, 112, 112, 134, 117, 107, 62]
	return StatBlock.new(128, values, 1.0, 4.2, 0.98, 112)


func test_describe_lists_the_stats_by_category() -> void:
	var species := Fx.species()
	species.display_name = "Glutschwinge"
	var expected := (
		"\n"
		. join(
			[
				"Glutschwinge · Level 128",
				"HP 393",
				"Melee: Strength 145 / Toughness 129",
				"Ranged: Precision 112 / Agility 112",
				"Mental: Willpower 134 / Resolve 117",
				"Speed 107 (4.2 m/s, cooldowns ×0.98) · Reflex 62",
			]
		)
	)
	assert_eq(BeastInfo.describe(species, _stats()), expected)
