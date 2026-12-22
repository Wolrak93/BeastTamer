extends GutTest
## Verifies that the shipped creature types have the breeding groups of the approved table
## (Breeding spec §3.1). Update this table AND the spec together.

const G = CreatureTypeData.BreedingGroup
const DIR := "res://data/creature_types/"

const EXPECTED := {
	&"plant": G.NATURE,
	&"insect": G.NATURE,
	&"beast": G.NATURE,
	&"fey": G.NATURE,
	&"dragon": G.SCALED,
	&"aquatic": G.SCALED,
	&"avian": G.SCALED,
	&"rock": G.MINERAL,
	&"construct": G.MINERAL,
	&"blaze": G.ELEMENTAL,
	&"charged": G.ELEMENTAL,
	&"frost": G.ELEMENTAL,
	&"undead": G.DARK,
	&"fiend": G.DARK,
	&"aberration": G.DARK,
	&"ooze": G.DARK,
}


func test_every_creature_type_has_its_breeding_group() -> void:
	var seen := 0
	for file in DirAccess.get_files_at(DIR):
		if not file.ends_with(".tres"):
			continue
		var type := load(DIR + file) as CreatureTypeData
		assert_true(EXPECTED.has(type.id), "%s is in the table" % type.id)
		assert_eq(type.breeding_group, EXPECTED.get(type.id), String(type.id))
		seen += 1
	assert_eq(seen, EXPECTED.size())
