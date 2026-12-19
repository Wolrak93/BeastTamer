extends GutTest
## Abilities of Combat model v2 (spec §5.2, §5.3): the six new abilities, the pools of 7,
## Funkenwerk's default loadout and the Water conversion.

const D = DamageType.Type
const C = AbilityData.Category
const S = AbilityData.Shape
const E = AbilityData.Effect
const ABILITY_DIR := "res://data/abilities/"

## Spec §5.3: [display name, category, damage types, shape, effect, reach].
## Reach 0 means a circle around the user.
const NEW_ABILITIES := {
	&"dread_whisper": ["Dread Whisper", C.MENTAL, [D.PSYCHIC], S.SINGLE, E.SLOW, 7.0],
	&"hypnotic_bloom": ["Hypnotic Bloom", C.MENTAL, [D.PSYCHIC], S.CONE, E.IMMOBILIZE, 0.0],
	&"crystal_flash": ["Crystal Flash", C.RANGED, [D.RADIANT], S.CIRCLE, E.NONE, 0.0],
	&"prism_beam": ["Prism Beam", C.RANGED, [D.RADIANT], S.PROJECTILE, E.NONE, 9.0],
	&"abyssal_gaze": ["Abyssal Gaze", C.MENTAL, [D.PSYCHIC], S.SINGLE, E.WEAKEN, 7.0],
	&"solar_flare": ["Solar Flare", C.MENTAL, [D.RADIANT], S.CIRCLE, E.NONE, 0.0],
}


func _ability(id: StringName) -> AbilityData:
	return load(ABILITY_DIR + String(id) + ".tres") as AbilityData


func test_new_abilities_match_the_spec() -> void:
	for id: StringName in NEW_ABILITIES:
		var ability := _ability(id)
		assert_not_null(ability, "missing %s.tres" % id)
		if ability == null:
			continue
		var row: Array = NEW_ABILITIES[id]
		assert_eq(ability.id, id)
		assert_eq(ability.display_name, row[0], "%s display name" % id)
		assert_eq(int(ability.category), row[1], "%s category" % id)
		assert_eq(ability.damage_types, row[2], "%s damage types" % id)
		assert_eq(int(ability.shape), row[3], "%s shape" % id)
		assert_eq(int(ability.effect), row[4], "%s effect" % id)
		assert_eq(ability.reach, row[5], "%s reach" % id)


func test_new_abilities_are_valid_and_deal_damage() -> void:
	for id: StringName in NEW_ABILITIES:
		var ability := _ability(id)
		if ability == null:
			continue
		assert_true(ability.is_damaging(), "%s deals damage" % id)
		assert_eq(DataValidator.validate_ability(ability), [] as Array[String], str(id))
