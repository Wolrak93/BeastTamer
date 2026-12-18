extends GutTest
## Tests for TeamMember: one team slot with its loadout (Cycle 2 spec §3.2).

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_empty_loadout_means_the_default_loadout() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	assert_eq(Fx.ids(TeamMember.of(beast).get_loadout()), Fx.ids(beast.specials))


func test_chosen_loadout_is_used() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	var chosen := beast.ability_pool.slice(2, 6)
	assert_eq(Fx.ids(TeamMember.of(beast, chosen).get_loadout()), Fx.ids(chosen))


func test_random_pick_has_no_species() -> void:
	var member := TeamMember.random_pick()
	assert_true(member.random)
	assert_null(member.species)
