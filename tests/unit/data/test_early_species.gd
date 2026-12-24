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
## Spec §5.3: the default loadout, in slot order.
const LOADOUTS := {
	&"blitzling": [&"repulsor_pulse", &"flicker", &"overcharge", &"dash"],
	&"glibber": [&"acid_drop", &"sticky_goo", &"jelly_body", &"rest"],
	&"hutpilz": [&"spore_cloud", &"hypnotic_bloom", &"root_grip", &"sap_mend"],
	&"streuner": [&"nip", &"shoulder_charge", &"bark", &"rest"],
}
## At most this tall compared with the smallest of the six test beasts, like the starters.
const MAX_RELATIVE_HEIGHT := 0.75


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


func _early() -> Array[BeastSpeciesData]:
	return Roster.load_species(Roster.EARLY_DIR)


func _height(species: BeastSpeciesData) -> float:
	var model := species.model_scene.instantiate() as Node3D
	var height := MeshBounds.of(model).size.y * species.model_scale
	model.free()
	return height


func test_the_four_species_are_complete() -> void:
	assert_eq(_early().map(func(s: BeastSpeciesData) -> StringName: return s.id), LOADOUTS.keys())
	for species in _early():
		assert_eq(DataValidator.validate_species(species), [] as Array[String], str(species.id))
		assert_not_null(species.model_scene, "%s has a model" % species.id)
		assert_eq(species.ability_pool.size(), BeastSpeciesData.MAX_POOL, str(species.id))
		assert_eq(
			species.specials.map(func(a: AbilityData) -> StringName: return a.id),
			LOADOUTS[species.id]
		)
		assert_false(species.genderless, str(species.id))


func test_they_are_weaker_than_most_starters() -> void:
	for species in _early():
		assert_between(species.get_base_total(), 220, 260, str(species.id))


func test_they_are_small() -> void:
	var smallest := INF
	for species in Roster.load_species():
		smallest = minf(smallest, _height(species))
	for species in _early():
		assert_lt(_height(species), smallest * MAX_RELATIVE_HEIGHT, str(species.id))


func test_early_species_and_starters_are_described() -> void:
	for species in _early() + Roster.load_species(Roster.STARTER_DIR):
		assert_ne(species.description, "", str(species.id))
