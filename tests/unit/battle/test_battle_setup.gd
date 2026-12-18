extends GutTest
## Tests for BattleSetup / TeamSetup (who fights, who commands) and their validation.

const Fx = preload("res://tests/helpers/fixtures.gd")


func _team(size: int, trainer: TrainerProfile = null) -> TeamSetup:
	var team := TeamSetup.new()
	for i in size:
		team.beasts.append(Fx.species())
	team.trainer = trainer
	return team


func _setup(teams: Array) -> BattleSetup:
	var setup := BattleSetup.new()
	setup.teams.assign(teams)
	return setup


func test_player_team_is_the_team_without_trainer() -> void:
	var setup := _setup([_team(2, TrainerProfile.new()), _team(2)])
	assert_eq(setup.get_player_team(), 1)


func test_no_player_team_when_every_team_has_a_trainer() -> void:
	var setup := _setup([_team(2, TrainerProfile.new()), _team(2, TrainerProfile.new())])
	assert_eq(setup.get_player_team(), -1)


func test_lineups_list_the_species_per_team() -> void:
	var setup := _setup([_team(1), _team(3, TrainerProfile.new())])
	var lineups := setup.get_lineups()
	assert_eq(lineups.size(), 2)
	assert_eq((lineups[1] as Array).size(), 3)


func test_valid_setup() -> void:
	var setup := _setup([_team(2), _team(2, TrainerProfile.new())])
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])


func test_needs_at_least_two_teams() -> void:
	assert_eq(DataValidator.validate_battle_setup(_setup([_team(2)])).size(), 1)


func test_every_team_needs_a_beast() -> void:
	var setup := _setup([_team(0), _team(2, TrainerProfile.new())])
	assert_eq(DataValidator.validate_battle_setup(setup).size(), 1)


func test_rejects_empty_beast_slots() -> void:
	var team := _team(1, TrainerProfile.new())
	team.beasts.append(null)
	assert_eq(DataValidator.validate_battle_setup(_setup([_team(1), team])).size(), 1)


func test_at_most_one_player_team() -> void:
	assert_eq(DataValidator.validate_battle_setup(_setup([_team(1), _team(1)])).size(), 1)
