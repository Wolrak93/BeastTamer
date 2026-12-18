extends GutTest
## Tests for BattleSetup: who commands each team and the line-ups handed to BattleManager.

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_player_team_is_the_team_without_trainer() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(2, TrainerProfile.new()), Fx.team_setup(2)])
	assert_eq(setup.get_player_team(), 1)


func test_no_player_team_when_every_team_has_a_trainer() -> void:
	var setup := Fx.battle_setup(
		[Fx.team_setup(2, TrainerProfile.new()), Fx.team_setup(2, TrainerProfile.new())]
	)
	assert_eq(setup.get_player_team(), -1)


func test_lineups_list_the_species_per_team() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(3, TrainerProfile.new())])
	var lineups := setup.get_lineups()
	assert_eq(lineups.size(), 2)
	assert_eq(Fx.ids(lineups[1]), [&"beast_0", &"beast_1", &"beast_2"])
