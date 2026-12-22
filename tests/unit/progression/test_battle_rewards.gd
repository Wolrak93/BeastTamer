extends GutTest
## Tests for BattleRewards, the XP after a battle (Individual beasts spec §5.2, §7.2).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _stats := StatConfig.new()
var _xp := XpConfig.new()


func _beast(level: int) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = level
	return BeastInstance.create(Fx.species_with_pool(&"kin", 6, 4), level, rng, _stats, _xp)


## A BeastState of [param team] at [param level] (a test species unless [param species] is
## given), down when [param defeated].
func _state(team: int, level: int, defeated: bool, species: BeastSpeciesData = null) -> BeastState:
	if species == null:
		species = Fx.species()
	var stats := StatBlock.compute(species, level, _stats)
	var state := BeastState.new(species, team, stats)
	if defeated:
		state.apply_damage(999999)
	return state


func test_team_beasts_lists_the_collection_beasts_in_slot_order() -> void:
	var first := _beast(5)
	var second := _beast(9)
	var throw_away := _beast(7)
	var collection := Collection.new()
	collection.add(first)
	collection.add(second)
	var own := TeamSetup.new()
	(
		own
		. members
		. assign(
			[
				TeamMember.of_beast(first),
				TeamMember.of(Fx.species()),
				TeamMember.of_beast(throw_away),
				TeamMember.of_beast(second),
			]
		)
	)
	var setup := Fx.battle_setup([own, Fx.team_setup(1, TrainerProfile.new())])
	var expected: Array[BeastInstance] = [first, second]
	assert_eq(BattleRewards.team_beasts(setup, 0, collection), expected, "no throw-aways")
	assert_eq(BattleRewards.team_beasts(setup, 1, collection), [] as Array[BeastInstance])
	assert_eq(BattleRewards.team_beasts(setup, 0, null), [] as Array[BeastInstance], "no save")


func test_defeated_levels_are_the_enemies_that_are_down() -> void:
	var states: Array[BeastState] = [
		_state(0, 5, true),
		_state(1, 12, true),
		_state(1, 30, false),
		_state(1, 7, true),
	]
	assert_eq(BattleRewards.defeated_levels(states, 0), [12, 7] as Array[int])


func test_training_dummies_never_count() -> void:
	var states: Array[BeastState] = [_state(1, 20, true, Fx.dummy_species())]
	assert_eq(BattleRewards.defeated_levels(states, 0), [] as Array[int])


func test_every_beast_gets_its_full_xp() -> void:
	var low := _beast(5)
	var high := _beast(40)
	var expected_low := XpRules.battle_xp(5, [20], true, _xp)
	var expected_high := XpRules.battle_xp(40, [20], true, _xp)
	var results := BattleRewards.award([low, high] as Array[BeastInstance], [20], true, _stats, _xp)
	assert_eq(results.size(), 2)
	assert_eq(results[0].xp_gained, expected_low, "computed at its own level, nothing split")
	assert_eq(results[1].xp_gained, expected_high)
	assert_gt(low.level, 5)


func test_a_loss_counts_the_defeated_enemies_without_the_bonus() -> void:
	var beast := _beast(10)
	var results := BattleRewards.award([beast] as Array[BeastInstance], [10], false, _stats, _xp)
	assert_eq(results[0].xp_gained, XpRules.battle_xp(10, [10], false, _xp))


func test_nothing_defeated_gives_no_xp() -> void:
	var beast := _beast(10)
	var before := beast.xp
	var results := BattleRewards.award([beast] as Array[BeastInstance], [], false, _stats, _xp)
	assert_eq(results[0].xp_gained, 0)
	assert_eq(beast.xp, before)
	assert_eq(results[0].get_levels_gained(), 0)


func test_a_win_pays_coins_for_every_defeated_level() -> void:
	var economy := EconomyConfig.new()
	assert_eq(BattleRewards.coins([5, 5], true, economy), 100)
	assert_eq(BattleRewards.coins([12, 30], true, economy), 420)
	assert_eq(BattleRewards.coins([], true, economy), 0)


func test_only_a_win_pays() -> void:
	assert_eq(BattleRewards.coins([5, 5], false, EconomyConfig.new()), 0)


func test_a_practice_battle_pays_nothing() -> void:
	var states: Array[BeastState] = [_state(1, 20, true, Fx.dummy_species())]
	var defeated := BattleRewards.defeated_levels(states, 0)
	assert_eq(BattleRewards.coins(defeated, true, EconomyConfig.new()), 0)
