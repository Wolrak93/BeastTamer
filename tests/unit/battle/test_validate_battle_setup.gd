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
