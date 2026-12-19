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
	var copy: BeastSpeciesData = (
		_player_team([TeamMember.of(beast, chosen)]).get_lineups()[0][0].species
	)
	assert_eq(copy.id, &"glut")
	assert_eq(Fx.ids(copy.specials), Fx.ids(chosen))


func test_lineup_copy_without_loadout_takes_the_default_loadout() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	var copy: BeastSpeciesData = _player_team([TeamMember.of(beast)]).get_lineups()[0][0].species
	assert_eq(Fx.ids(copy.specials), Fx.ids(beast.specials))


func test_lineup_copies_leave_the_species_untouched() -> void:
	var beast := Fx.species_with_pool(&"glut", 6, 3)
	beast.base_hp = 130
	var default_ids := Fx.ids(beast.specials)
	var member := TeamMember.of(beast, beast.ability_pool.slice(3, 6))
	var copy: BeastSpeciesData = _player_team([member]).get_lineups()[0][0].species
	assert_ne(copy, beast, "a copy, not the species resource itself")
	assert_eq(copy.base_hp, beast.base_hp)
	assert_eq(Fx.ids(beast.specials), default_ids)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _roster() -> Array:
	return [Fx.species_with_pool(&"a", 4, 3), Fx.species_with_pool(&"b", 4, 3)]


func test_random_member_is_drawn_from_the_roster() -> void:
	var setup := _player_team([TeamMember.random_pick()])
	for seed_value in 10:
		var copy: BeastSpeciesData = setup.get_lineups(_roster(), _rng(seed_value))[0][0].species
		assert_has([&"a", &"b"], copy.id)


func test_random_member_skips_species_already_in_the_team() -> void:
	var roster := _roster()
	var setup := _player_team([TeamMember.of(roster[0]), TeamMember.random_pick()])
	for seed_value in 10:
		var lineup: Array = setup.get_lineups(roster, _rng(seed_value))[0]
		assert_eq(Fx.ids(lineup), [&"a", &"b"])


func test_random_members_differ_from_each_other() -> void:
	var setup := _player_team([TeamMember.random_pick(), TeamMember.random_pick()])
	for seed_value in 10:
		var ids := Fx.ids(setup.get_lineups(_roster(), _rng(seed_value))[0])
		assert_ne(ids[0], ids[1])


func test_random_member_takes_the_default_loadout() -> void:
	var roster := [Fx.species_with_pool(&"a", 6, 3)]
	var setup := _player_team([TeamMember.random_pick()])
	var copy: BeastSpeciesData = setup.get_lineups(roster, _rng(1))[0][0].species
	assert_eq(Fx.ids(copy.specials), Fx.ids((roster[0] as BeastSpeciesData).specials))


func test_dummy_copy_takes_the_chosen_creature_type() -> void:
	var fishy := Fx.creature_type(&"fishy")
	var member := Fx.dummy_member(fishy)
	var original_types := member.species.creature_types.duplicate()
	var copy: BeastSpeciesData = _player_team([member]).get_lineups()[0][0].species
	assert_true(copy.training_dummy)
	assert_eq(copy.creature_types.size(), 1)
	assert_eq(copy.creature_types[0], fishy)
	assert_eq(member.species.creature_types, original_types, "the species stays untouched")


func test_random_draws_never_pick_a_dummy() -> void:
	var roster := [Fx.dummy_species(), Fx.species_with_pool(&"real", 3, 3)]
	var rng := RandomNumberGenerator.new()
	for i in 20:
		rng.seed = i
		var copy: BeastSpeciesData = (
			_player_team([TeamMember.random_pick()]).get_lineups(roster, rng)[0][0].species
		)
		assert_eq(copy.id, &"real")


func test_dummy_copy_has_no_specials() -> void:
	var member := TeamMember.of(Fx.dummy_species(), [Fx.ability(&"leaked")])
	member.dummy_type = Fx.creature_type(&"fishy")
	var copy: BeastSpeciesData = _player_team([member]).get_lineups()[0][0].species
	assert_true(copy.specials.is_empty(), "a dummy's loadout never reaches the battle")
	assert_eq(member.loadout.size(), 1, "the member stays untouched")


func _roster_of(count: int) -> Array:
	var roster := []
	for i in count:
		roster.append(Fx.species_with_pool(StringName("pick_%d" % i), 6, 4))
	return roster


func test_resolved_draws_every_random_member_and_keeps_the_rest() -> void:
	var team := Fx.team_setup(1)
	team.members.append(TeamMember.random_pick())
	team.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])
	var resolved := setup.resolved(_roster_of(4), _rng(7))
	var members := resolved.teams[0].members
	assert_eq(members.size(), 3)
	assert_eq(members[0], team.members[0], "chosen members are kept as they are")
	for member in members:
		assert_false(member.random, "nothing is left to draw")
	assert_ne(members[1].species.id, members[2].species.id, "no species twice in a team")
	assert_eq(resolved.teams[1].trainer, setup.teams[1].trainer)
	assert_true(team.members[1].random, "the setup itself stays untouched")


func test_a_drawn_member_fights_with_the_default_loadout() -> void:
	var team := TeamSetup.new()
	team.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])
	var drawn: TeamMember = setup.resolved(_roster_of(2), _rng(3)).teams[0].members[0]
	assert_true(drawn.loadout.is_empty(), "empty loadout = default loadout")


func test_lineups_of_a_resolved_setup_never_change() -> void:
	var team := TeamSetup.new()
	team.members.append(TeamMember.random_pick())
	team.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())])
	var resolved := setup.resolved(_roster_of(6), _rng(11))
	var first := Fx.ids(resolved.get_lineups(_roster_of(6), _rng(1))[0])
	var second := Fx.ids(resolved.get_lineups(_roster_of(6), _rng(99))[0])
	assert_eq(first, second, "a resolved setup has nothing left to draw")


func test_lineups_carry_the_member_level() -> void:
	var team := Fx.team_setup(2)
	team.members[0].level = 140
	var combatants: Array = (
		Fx.battle_setup([team, Fx.team_setup(1, TrainerProfile.new())]).get_lineups()[0]
	)
	assert_true(combatants[0] is Combatant)
	assert_eq(combatants[0].level, 140)
	assert_eq(combatants[1].level, 0, "default level")


func test_a_drawn_random_member_keeps_its_slot_level() -> void:
	var member := TeamMember.random_pick()
	member.level = 77
	var setup := _player_team([member])
	var combatant: Combatant = setup.get_lineups(_roster(), _rng(1))[0][0]
	assert_eq(combatant.level, 77)
