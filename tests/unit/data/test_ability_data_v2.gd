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

## Spec §5.3: the new ability of each species, the 7th entry of its pool.
const NEW_BY_SPECIES := {
	&"aschmotte": &"dread_whisper",
	&"dornranke": &"hypnotic_bloom",
	&"felsbrecher": &"crystal_flash",
	&"funkenwerk": &"prism_beam",
	&"gezeitenschlund": &"abyssal_gaze",
	&"glutschwinge": &"solar_flare",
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


func test_a_pool_holds_seven_abilities() -> void:
	assert_eq(BeastSpeciesData.MAX_POOL, 7)


func test_every_pool_ends_with_its_new_ability() -> void:
	var roster := Roster.load_species()
	assert_eq(roster.size(), NEW_BY_SPECIES.size())
	for species in roster:
		assert_eq(species.ability_pool.size(), 7, "%s pool size" % species.id)
		assert_eq(species.ability_pool[-1].id, NEW_BY_SPECIES[species.id], str(species.id))


## ROADMAP item 4: Prism Beam replaces Arc Bolt at Q; Repulsor Pulse stays the ★ ability on R.
func test_funkenwerk_default_loadout_has_prism_beam() -> void:
	var funkenwerk := load("res://data/species/funkenwerk.tres") as BeastSpeciesData
	var ids: Array = funkenwerk.specials.map(func(a: AbilityData) -> StringName: return a.id)
	assert_eq(ids, [&"prism_beam", &"shock_field", &"overcharge", &"repulsor_pulse"])
	assert_true(
		funkenwerk.ability_pool.any(func(a: AbilityData) -> bool: return a.id == &"arc_bolt"),
		"Arc Bolt stays in the pool"
	)


## Spec §5.2: Water Jet, Tidal Slam and Gezeitenschlund's basic attack deal Water damage.
func test_water_conversion() -> void:
	assert_eq(_ability(&"water_jet").damage_types, [D.WATER])
	assert_eq(_ability(&"tidal_slam").damage_types, [D.WATER, D.BLUDGEONING])
	var gezeitenschlund := load("res://data/species/gezeitenschlund.tres") as BeastSpeciesData
	assert_eq(gezeitenschlund.basic_attack.damage_types, [D.WATER])
