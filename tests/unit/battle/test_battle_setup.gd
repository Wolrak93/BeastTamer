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


func _player_team(members: Array) -> BattleSetup:
	var team := TeamSetup.new()
	team.members.assign(members)
	return Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])


func test_lineup_copy_takes_the_member_loadout() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	var chosen := beast.ability_pool.slice(2, 6)
	var copy: BeastSpeciesData = _player_team([TeamMember.of(beast, chosen)]).get_lineups()[0][0]
	assert_eq(copy.id, &"glut")
	assert_eq(Fx.ids(copy.specials), Fx.ids(chosen))


func test_lineup_copy_without_loadout_takes_the_default_loadout() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	var copy: BeastSpeciesData = _player_team([TeamMember.of(beast)]).get_lineups()[0][0]
	assert_eq(Fx.ids(copy.specials), Fx.ids(beast.specials))


func test_lineup_copies_leave_the_species_untouched() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	var default_ids := Fx.ids(beast.specials)
	var member := TeamMember.of(beast, beast.ability_pool.slice(3, 6))
	var copy: BeastSpeciesData = _player_team([member]).get_lineups()[0][0]
	assert_ne(copy, beast, "a copy, not the species resource itself")
	assert_eq(copy.max_hp, beast.max_hp)
	assert_eq(Fx.ids(beast.specials), default_ids)
