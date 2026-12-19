extends GutTest
## Verifies the shipped creature type data matches the approved spec table
## (Combat model v2 spec §6.2). Rows: [affinities, resistances, vulnerabilities, immunities].
## When balancing changes the data on purpose, update this table AND the spec together.

const D = DamageType.Type
const DIR := "res://data/creature_types/"
const TYPE_CONFIG_PATH := "res://data/type_config.tres"

const EXPECTED := {
	&"beast": [[D.SLASHING, D.PIERCING], [D.BLUDGEONING, D.NECROTIC], [D.PSYCHIC, D.POISON], []],
	&"dragon": [[D.FIRE, D.SLASHING], [D.FIRE, D.SLASHING], [D.COLD, D.PIERCING], []],
	&"rock":
	[
		[D.BLUDGEONING, D.PIERCING],
		[D.SLASHING, D.POISON, D.LIGHTNING],
		[D.BLUDGEONING, D.SONIC, D.WATER],
		[],
	],
	&"plant":
	[
		[D.POISON, D.PIERCING],
		[D.BLUDGEONING, D.WATER, D.LIGHTNING],
		[D.FIRE, D.COLD, D.NECROTIC],
		[]
	],
	&"insect": [[D.PIERCING, D.ACID], [D.PIERCING, D.ACID], [D.FIRE, D.PSYCHIC], []],
	&"aquatic": [[D.WATER, D.COLD], [D.FIRE, D.COLD, D.WATER], [D.LIGHTNING, D.POISON], []],
	&"undead":
	[[D.NECROTIC, D.COLD], [D.NECROTIC, D.COLD], [D.RADIANT, D.BLUDGEONING, D.FIRE], [D.POISON]],
	&"fey":
	[[D.PSYCHIC, D.RADIANT], [D.PSYCHIC, D.RADIANT], [D.NECROTIC, D.POISON, D.SLASHING], []],
	&"construct":
	[
		[D.BLUDGEONING, D.LIGHTNING],
		[D.PIERCING, D.PSYCHIC],
		[D.ACID, D.LIGHTNING, D.WATER],
		[D.POISON],
	],
	&"aberration": [[D.PSYCHIC, D.ACID], [D.PSYCHIC, D.ACID], [D.RADIANT, D.SONIC], []],
	&"blaze": [[D.FIRE, D.RADIANT], [D.RADIANT], [D.WATER, D.COLD], [D.FIRE]],
	&"frost": [[D.COLD, D.PIERCING], [D.WATER], [D.FIRE, D.BLUDGEONING], [D.COLD]],
	&"charged": [[D.LIGHTNING, D.SONIC], [D.SONIC], [D.WATER, D.ACID], [D.LIGHTNING]],
	&"avian":
	[[D.SLASHING, D.SONIC], [D.BLUDGEONING, D.COLD], [D.PIERCING, D.LIGHTNING, D.SLASHING], []],
	&"ooze": [[D.ACID, D.POISON], [D.SLASHING, D.PIERCING, D.ACID], [D.LIGHTNING, D.SONIC], []],
	&"fiend": [[D.FIRE, D.NECROTIC], [D.FIRE, D.NECROTIC], [D.RADIANT, D.COLD], []],
}

const SPECIES_DIR := "res://data/species/"

## Combat model v2 spec §7.1: creature types of every roster species, in data order.
const SPECIES_TYPES := {
	&"aschmotte": [&"insect", &"undead"],
	&"dornranke": [&"plant"],
	&"felsbrecher": [&"rock"],
	&"funkenwerk": [&"construct", &"charged"],
	&"gezeitenschlund": [&"aquatic"],
	&"glutschwinge": [&"dragon", &"blaze"],
}


func _load(id: StringName) -> CreatureTypeData:
	return load(DIR + String(id) + ".tres") as CreatureTypeData


func _assert_same_set(actual: Array, expected: Array, label: String) -> void:
	var a := actual.duplicate()
	var e := expected.duplicate()
	a.sort()
	e.sort()
	assert_eq(a, e, label)


func test_there_are_exactly_sixteen_creature_type_files() -> void:
	var files := Array(DirAccess.get_files_at(DIR)).filter(
		func(f: String) -> bool: return f.ends_with(".tres")
	)
	assert_eq(files.size(), 16, "files: %s" % [files])


func test_every_creature_type_matches_spec() -> void:
	for id: StringName in EXPECTED:
		var data := _load(id)
		assert_not_null(data, "missing %s.tres" % id)
		if data == null:
			continue
		var row: Array = EXPECTED[id]
		assert_eq(data.id, id, "id of %s" % id)
		assert_ne(data.display_name, "", "display_name of %s" % id)
		_assert_same_set(data.affinities, row[0], "%s affinities" % id)
		_assert_same_set(data.resistances, row[1], "%s resistances" % id)
		_assert_same_set(data.vulnerabilities, row[2], "%s vulnerabilities" % id)
		_assert_same_set(data.immunities, row[3], "%s immunities" % id)


func test_species_have_their_creature_types() -> void:
	for species_id: StringName in SPECIES_TYPES:
		var species := load(SPECIES_DIR + String(species_id) + ".tres") as BeastSpeciesData
		assert_not_null(species, "missing %s.tres" % species_id)
		if species == null:
			continue
		var ids: Array = species.creature_types.map(
			func(t: CreatureTypeData) -> StringName: return t.id
		)
		assert_eq(ids, SPECIES_TYPES[species_id], "creature types of %s" % species_id)


func test_shipped_type_config_uses_spec_defaults() -> void:
	var config := load(TYPE_CONFIG_PATH) as TypeConfig
	assert_not_null(config)
	if config == null:
		return
	assert_eq(config.vulnerable, 1.5)
	assert_eq(config.resist, 0.5)
	assert_eq(config.immune, 0.0)
	assert_eq(config.affinity, 1.25)
	assert_eq(config.clamp_min, 0.25)
	assert_eq(config.clamp_max, 3.0)


func test_dragon_flame_blade_vs_plant_end_to_end() -> void:
	# Flame Blade (Slashing + Fire) by a Dragon vs a Plant (Combat model v2 spec §6.2).
	# Plant is vulnerable to Fire (1.5) and neutral to Slashing (1.0): 1.5, Dragon affinity
	# x1.25 = 1.875.
	var chart := TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig)
	var mult := chart.get_multiplier([D.SLASHING, D.FIRE], [_load(&"dragon")], [_load(&"plant")])
	assert_almost_eq(mult, 1.875, 0.0001)


func test_water_against_rock_end_to_end() -> void:
	# Rock lost its Poison immunity and gained a Water weakness (Combat model v2 spec §6.3).
	var chart := TypeChart.new(load(TYPE_CONFIG_PATH) as TypeConfig)
	var neutral: Array = []
	assert_almost_eq(chart.get_multiplier([D.WATER], neutral, [_load(&"rock")]), 1.5, 0.0001)
	assert_almost_eq(chart.get_multiplier([D.POISON], neutral, [_load(&"rock")]), 0.5, 0.0001)


func test_new_creature_types_have_their_display_names() -> void:
	var names := {
		&"blaze": "Blaze",
		&"frost": "Frost",
		&"charged": "Charged",
		&"avian": "Avian",
		&"ooze": "Ooze",
		&"fiend": "Fiend",
	}
	for id: StringName in names:
		var data := _load(id)
		assert_not_null(data, "missing %s.tres" % id)
		if data != null:
			assert_eq(data.display_name, names[id])
