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
