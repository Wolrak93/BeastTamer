extends GutTest
## The five starters (Starter beasts spec): their abilities, values and the type pentagon.

const D = DamageType.Type
const C = AbilityData.Category
const S = AbilityData.Shape
const E = AbilityData.Effect

## Spec §5.3: [damage types, category, shape, power, cooldown, effect].
const NEW_ABILITIES := {
	&"acid_drop": [[D.ACID], C.RANGED, S.PROJECTILE, 14.0, 7.0, E.NONE],
	&"twin_horn_jab": [[D.PIERCING], C.MELEE, S.SINGLE, 14.0, 6.0, E.NONE],
	&"talon_scratch": [[D.SLASHING], C.MELEE, S.SINGLE, 15.0, 5.0, E.NONE],
	&"shrill_peep": [[D.SONIC], C.RANGED, S.PROJECTILE, 12.0, 6.0, E.NONE],
	&"fixating_stare": [[], C.NONE, S.SINGLE, 0.0, 12.0, E.IMMOBILIZE],
	&"buzzing_frenzy": [[], C.NONE, S.SELF, 0.0, 14.0, E.BUFF],
	&"flicker": [[], C.NONE, S.SELF, 0.0, 14.0, E.SHIELD],
	&"soothing_glow": [[], C.NONE, S.CIRCLE, 0.0, 16.0, E.HEAL],
	&"rest": [[], C.NONE, S.SELF, 0.0, 18.0, E.HEAL],
}


func test_new_abilities_match_the_spec() -> void:
	for id: StringName in NEW_ABILITIES:
		var path := "res://data/abilities/%s.tres" % id
		assert_true(ResourceLoader.exists(path), path)
		if not ResourceLoader.exists(path):
			continue
		var ability := load(path) as AbilityData
		var actual := [
			Array(ability.damage_types),
			ability.category,
			ability.shape,
			ability.power,
			ability.cooldown,
			ability.effect,
		]
		var expected: Array = NEW_ABILITIES[id]
		for i in expected.size():
			assert_eq(actual[i], expected[i], "%s field %d" % [id, i])
