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


func _beast() -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var species := Fx.species_with_pool(&"glut", 6, 3)
	return BeastInstance.create(species, 12, rng, StatConfig.new(), XpConfig.new())


func test_a_beast_member_takes_species_level_and_name_from_the_beast() -> void:
	var beast := _beast()
	beast.nickname = "Ember"
	var member := TeamMember.of_beast(beast)
	assert_same(member.beast, beast)
	assert_same(member.species, beast.species)
	member.level = 99
	assert_eq(member.get_level(), 12, "the beast's level wins")
	assert_eq(member.get_display_name(), "Ember")


func test_a_beast_member_fights_with_the_beast_loadout() -> void:
	var beast := _beast()
	beast.loadout.assign([beast.species.ability_pool[5]])
	var member := TeamMember.of_beast(beast)
	assert_eq(Fx.ids(member.get_loadout()), [&"glut_5"])
	beast.loadout.clear()
	assert_eq(Fx.ids(member.get_loadout()), Fx.ids(beast.species.specials), "empty = default")


func test_the_chosen_loadout_is_the_array_to_edit() -> void:
	var beast := _beast()
	var member := TeamMember.of_beast(beast)
	member.get_chosen_loadout().clear()
	assert_true(beast.loadout.is_empty(), "edits reach the beast")
	var plain := TeamMember.of(beast.species)
	plain.get_chosen_loadout().append(beast.species.ability_pool[0])
	assert_eq(plain.loadout.size(), 1)


func test_a_species_member_keeps_its_own_level_and_name() -> void:
	var member := TeamMember.of(Fx.species_with_pool(&"glut", 6, 3))
	member.level = 40
	assert_eq(member.get_level(), 40)
	assert_eq(member.get_display_name(), "Test Beast")
