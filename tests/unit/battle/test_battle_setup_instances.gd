extends GutTest
## Tests for BattleSetup with individual beasts (Individual beasts spec §7.1).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _stats := StatConfig.new()
var _xp := XpConfig.new()


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _species(id: StringName) -> BeastSpeciesData:
	return Fx.species_with_pool(id, 6, 4)


func _beast(level: int) -> BeastInstance:
	return BeastInstance.create(_species(&"own"), level, _rng(1), _stats, _xp)


## [param own] against [param enemy] (TeamMembers), with individual beasts.
func _setup(own: Array, enemy: Array) -> BattleSetup:
	var own_team := TeamSetup.new()
	own_team.members.assign(own)
	var enemy_team := TeamSetup.new()
	enemy_team.members.assign(enemy)
	enemy_team.trainer = TrainerProfile.new()
	var setup := Fx.battle_setup([own_team, enemy_team])
	setup.individual_beasts = true
	return setup


func test_members_without_a_beast_get_a_throw_away_instance() -> void:
	var enemy := TeamMember.of(_species(&"foe"))
	enemy.level = 30
	var setup := _setup([TeamMember.of_beast(_beast(5))], [enemy])
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	var member: TeamMember = resolved.teams[1].members[0]
	assert_not_null(member.beast)
	assert_eq(member.beast.level, 30)
	assert_eq(member.beast.species.id, &"foe")
	assert_true(member.beast.genome.has_group(GeneGroups.stat_group(Stat.Type.HP)), "a genome")
	assert_null(enemy.beast, "the setup's member stays untouched")
	assert_true(resolved.individual_beasts)


func test_own_beasts_stay_the_collection_objects() -> void:
	var beast := _beast(5)
	var setup := _setup([TeamMember.of_beast(beast)], [TeamMember.of(_species(&"foe"))])
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	assert_same(resolved.teams[0].members[0].beast, beast)


func test_an_unset_level_becomes_the_default_level() -> void:
	var setup := _setup([TeamMember.of_beast(_beast(5))], [TeamMember.of(_species(&"foe"))])
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	assert_eq(resolved.teams[1].members[0].beast.level, _stats.default_level)


func test_a_chosen_enemy_loadout_is_kept() -> void:
	var foe := _species(&"foe")
	var chosen := foe.ability_pool.slice(2, 6)
	var setup := _setup([TeamMember.of_beast(_beast(5))], [TeamMember.of(foe, chosen)])
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	assert_eq(Fx.ids(resolved.teams[1].members[0].beast.loadout), Fx.ids(chosen))


func test_random_members_are_drawn_first_then_get_an_instance() -> void:
	var random := TeamMember.random_pick()
	random.level = 20
	var setup := _setup([TeamMember.of_beast(_beast(5))], [random])
	var roster := [_species(&"pick_0"), _species(&"pick_1")]
	var member: TeamMember = setup.resolved(roster, _rng(3), _stats, _xp).teams[1].members[0]
	assert_false(member.random)
	assert_not_null(member.beast)
	assert_eq(member.beast.level, 20)


func test_training_dummies_never_get_an_instance() -> void:
	var setup := _setup([TeamMember.of_beast(_beast(5))], [Fx.dummy_member(Fx.creature_type())])
	var resolved := setup.resolved([], _rng(2), _stats, _xp)
	assert_null(resolved.teams[1].members[0].beast)


func test_resolving_again_keeps_the_instances() -> void:
	var setup := _setup([TeamMember.of_beast(_beast(5))], [TeamMember.of(_species(&"foe"))])
	var first := setup.resolved([], _rng(2), _stats, _xp)
	var again := first.resolved([], _rng(9))
	assert_same(
		again.teams[1].members[0].beast,
		first.teams[1].members[0].beast,
		"a restart fights the same enemy"
	)


func test_without_the_flag_no_instances_are_made() -> void:
	var setup := _setup([TeamMember.of(_species(&"own"))], [TeamMember.of(_species(&"foe"))])
	setup.individual_beasts = false
	var resolved := setup.resolved([], _rng(2))
	assert_null(resolved.teams[0].members[0].beast)
	assert_null(resolved.teams[1].members[0].beast)


func test_lineups_take_level_ivs_training_and_loadout_from_the_beast() -> void:
	var beast := _beast(40)
	var setup := _setup([TeamMember.of_beast(beast)], [TeamMember.of(_species(&"foe"))])
	var combatant: Combatant = setup.resolved([], _rng(2), _stats, _xp).get_lineups()[0][0]
	assert_eq(combatant.level, 40)
	assert_eq(combatant.ivs, beast.get_ivs())
	assert_eq(combatant.training, beast.training)
	assert_eq(Fx.ids(combatant.species.specials), Fx.ids(beast.get_loadout()))
