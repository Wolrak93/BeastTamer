extends GutTest
## Tests for Roster: the playable species from data/species.

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_loads_every_species_sorted_by_id() -> void:
	assert_eq(
		Fx.ids(Roster.load_species()),
		[
			&"aschmotte",
			&"dornranke",
			&"felsbrecher",
			&"funkenwerk",
			&"gezeitenschlund",
			&"glutschwinge"
		]
	)


func test_load_all_joins_the_three_folders_sorted_by_id() -> void:
	var ids := Fx.ids(Roster.load_all())
	assert_eq(ids.size(), 15)
	for dir: String in [Roster.SPECIES_DIR, Roster.STARTER_DIR, Roster.EARLY_DIR]:
		for id: StringName in Fx.ids(Roster.load_species(dir)):
			assert_eq(ids.count(id), 1, str(id))
	var sorted := ids.duplicate()
	sorted.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	assert_eq(ids, sorted)
