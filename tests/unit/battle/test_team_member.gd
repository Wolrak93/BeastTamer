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


func test_level_defaults_to_the_default_level_marker() -> void:
	assert_eq(TeamMember.new().level, 0, "0 = StatConfig.default_level")


## Combat model v2 spec §2: a beast level is 1–256; 0 stands for the default level.
func test_validator_checks_the_member_level() -> void:
	for level in [0, 1, 256]:
		var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(1, TrainerProfile.new())])
		setup.teams[0].members[0].level = level
		assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String], str(level))
	for level in [-1, 257]:
		var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(1, TrainerProfile.new())])
		setup.teams[0].members[0].level = level
		var errors := DataValidator.validate_battle_setup(setup)
		assert_eq(errors.size(), 1, str(level))
		if errors.size() == 1:
			assert_string_contains(errors[0], "level")
