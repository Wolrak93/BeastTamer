extends GutTest
## Tests for DataValidator.validate_battle_setup: teams, members and loadouts.

const Fx = preload("res://tests/helpers/fixtures.gd")


func _assert_error(errors: Array[String], fragment: String) -> void:
	var found := errors.any(func(e: String) -> bool: return e.containsn(fragment))
	assert_true(found, "expected an error containing '%s', got %s" % [fragment, errors])


func _enemy() -> TeamSetup:
	return Fx.team_setup(1, TrainerProfile.new())


func test_valid_setup() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(2), Fx.team_setup(2, TrainerProfile.new())])
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_needs_at_least_two_teams() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(2)])
	assert_eq(DataValidator.validate_battle_setup(setup).size(), 1)


func test_every_team_needs_a_beast() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(0), _enemy()])
	assert_eq(DataValidator.validate_battle_setup(setup).size(), 1)


func test_rejects_empty_member_slots() -> void:
	var team := _enemy()
	team.members.append(null)
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	_assert_error(DataValidator.validate_battle_setup(setup), "empty beast slot")


func test_rejects_members_without_species() -> void:
	var team := _enemy()
	team.members.append(TeamMember.new())
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	_assert_error(DataValidator.validate_battle_setup(setup), "empty beast slot")


func test_at_most_one_player_team() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(1)])
	assert_eq(DataValidator.validate_battle_setup(setup).size(), 1)


func _with_player_member(member: TeamMember) -> BattleSetup:
	var player := TeamSetup.new()
	player.members.append(member)
	return Fx.battle_setup([player, _enemy()])


func test_loadout_from_the_pool_is_valid() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := _with_player_member(TeamMember.of(beast, beast.ability_pool.slice(2, 6)))
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_loadout_holds_at_most_four_abilities() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := _with_player_member(TeamMember.of(beast, beast.ability_pool))
	_assert_error(DataValidator.validate_battle_setup(setup), "at most 4")


func test_loadout_abilities_come_from_the_pool() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := _with_player_member(TeamMember.of(beast, [Fx.ability(&"stolen")]))
	_assert_error(DataValidator.validate_battle_setup(setup), "stolen")


func test_loadout_abilities_are_distinct() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var twice := [beast.ability_pool[0], beast.ability_pool[0]]
	var setup := _with_player_member(TeamMember.of(beast, twice))
	_assert_error(DataValidator.validate_battle_setup(setup), "duplicate")


func test_same_species_twice_in_a_team_is_rejected() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := Fx.battle_setup([TeamSetup.from_species([beast, beast]), _enemy()])
	_assert_error(DataValidator.validate_battle_setup(setup), "twice")


func test_mirror_match_across_teams_is_allowed() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 4)
	var setup := Fx.battle_setup(
		[TeamSetup.from_species([beast]), TeamSetup.from_species([beast], TrainerProfile.new())]
	)
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_random_member_needs_no_species() -> void:
	var setup := _with_player_member(TeamMember.random_pick())
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_dummy_needs_a_creature_type() -> void:
	var team := TeamSetup.new()
	team.members.assign([Fx.dummy_member(null)])
	team.trainer = TrainerProfile.new()
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	_assert_error(DataValidator.validate_battle_setup(setup), "dummy_type")


func test_several_dummies_in_one_team_are_fine() -> void:
	var team := TeamSetup.new()
	var fishy := Fx.creature_type(&"fishy")
	team.members.assign([Fx.dummy_member(fishy), Fx.dummy_member(fishy)])
	team.trainer = TrainerProfile.new()
	var setup := Fx.battle_setup([Fx.team_setup(1), team])
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func _dummy_team(trainer: TrainerProfile = TrainerProfile.new()) -> TeamSetup:
	var team := TeamSetup.new()
	team.members.assign([Fx.dummy_member(Fx.creature_type(&"fishy"))])
	team.trainer = trainer
	return team


func test_a_battle_of_only_dummies_is_rejected() -> void:
	var setup := Fx.battle_setup([_dummy_team(null), _dummy_team()])
	_assert_error(DataValidator.validate_battle_setup(setup), "not a training dummy")


func test_a_random_member_counts_as_a_real_beast_against_dummies() -> void:
	var player := TeamSetup.new()
	player.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([player, _dummy_team()])
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


## User decision 2026-12-19: an enemy team is all training dummies or has none.
func test_a_team_mixing_dummies_and_beasts_is_rejected() -> void:
	var enemy := Fx.team_setup(1, TrainerProfile.new())
	enemy.members.append(Fx.dummy_member(Fx.creature_type(&"fishy")))
	var setup := Fx.battle_setup([Fx.team_setup(1), enemy])
	_assert_error(DataValidator.validate_battle_setup(setup), "mixes training dummies")


func test_a_team_mixing_dummies_and_random_members_is_rejected() -> void:
	var enemy := _dummy_team()
	enemy.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([Fx.team_setup(1), enemy])
	_assert_error(DataValidator.validate_battle_setup(setup), "mixes training dummies")


func test_an_empty_slot_next_to_a_dummy_is_no_mix() -> void:
	var enemy := _dummy_team()
	enemy.members.append(TeamMember.new())
	var errors := DataValidator.validate_battle_setup(Fx.battle_setup([Fx.team_setup(1), enemy]))
	_assert_error(errors, "empty beast slot")
	assert_false(errors.any(func(e: String) -> bool: return e.contains("mixes")), str(errors))
