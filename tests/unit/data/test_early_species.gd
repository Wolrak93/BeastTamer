extends GutTest
## The four species of the first wild area (New game spec §5): their abilities and values.

const D = DamageType.Type
const C = AbilityData.Category
const S = AbilityData.Shape
const E = AbilityData.Effect

## Spec §5.4: [damage types, category, shape, power, cooldown, effect, magnitude, duration].
const NEW_ABILITIES := {
	&"nip": [[D.PIERCING], C.MELEE, S.SINGLE, 13.0, 5.0, E.NONE, 0.0, 0.0],
	&"scratch": [[D.SLASHING], C.MELEE, S.SINGLE, 12.0, 5.0, E.NONE, 0.0, 0.0],
	&"bark": [[], C.NONE, S.SINGLE, 0.0, 12.0, E.WEAKEN, 0.2, 4.0],
	&"sticky_goo": [[D.POISON], C.RANGED, S.CIRCLE, 8.0, 10.0, E.SLOW, 0.4, 4.0],
	&"jelly_body": [[], C.NONE, S.SELF, 0.0, 14.0, E.SHIELD, 0.35, 4.0],
}


func test_new_abilities_match_the_spec() -> void:
	for id: StringName in NEW_ABILITIES:
		var path := "res://data/abilities/%s.tres" % id
		assert_true(ResourceLoader.exists(path), path)
		if not ResourceLoader.exists(path):
			continue
		var ability := load(path) as AbilityData
		var expected: Array = NEW_ABILITIES[id]
		assert_eq(Array(ability.damage_types), expected[0], "%s damage types" % id)
		assert_eq(
			[ability.category, ability.shape, ability.effect],
			[expected[1], expected[2], expected[5]],
			str(id)
		)
		var numbers := [
			ability.power, ability.cooldown, ability.effect_magnitude, ability.effect_duration
		]
		var wanted := [expected[3], expected[4], expected[6], expected[7]]
		for i in numbers.size():
			assert_almost_eq(numbers[i], wanted[i], 0.0001, "%s number %d" % [id, i])
