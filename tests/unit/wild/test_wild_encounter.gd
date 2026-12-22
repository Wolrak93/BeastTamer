extends GutTest
## Tests for WildEncounter: number, species and level of wild beasts (Obtaining beasts spec §3.2).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _area: WildAreaData
var _config: WildConfig
var _genetics: GeneticsConfig
var _rng: RandomNumberGenerator


func before_each() -> void:
	_area = WildAreaData.new()
	_area.level_min = 1
	_area.level_max = 256
	_area.species.assign(
		[Fx.species_with_pool(&"first", 6, 4), Fx.species_with_pool(&"second", 6, 4)]
	)
	_config = WildConfig.new()
	_genetics = GeneticsConfig.new()
	_rng = RandomNumberGenerator.new()
	_rng.seed = 3


func _own(levels: Array) -> Array[BeastInstance]:
	var beasts: Array[BeastInstance] = []
	for level: int in levels:
		var beast := BeastInstance.new()
		beast.species = _area.species[0]
		beast.level = level
		beasts.append(beast)
	return beasts


func _roll(own: Array[BeastInstance]) -> Array[BeastInstance]:
	return WildEncounter.roll(
		_area, own, _rng, _config, StatConfig.new(), XpConfig.new(), _genetics
	)


## The numbers of wild beasts in 60 encounters, without repeats.
func _group_sizes(own: Array[BeastInstance]) -> Array:
	var sizes := {}
	for i in 60:
		sizes[_roll(own).size()] = true
	var result := sizes.keys()
	result.sort()
	return result


func test_one_or_as_many_as_the_own_team() -> void:
	assert_eq(_group_sizes(_own([10])), [1])
	assert_eq(_group_sizes(_own([10, 10])), [1, 2])
	assert_eq(_group_sizes(_own([10, 10, 10])), [1, 3])


func test_the_single_chance() -> void:
	_config.single_chance = 0.0
	assert_eq(_group_sizes(_own([10, 10])), [2])
	_config.single_chance = 1.0
	assert_eq(_group_sizes(_own([10, 10])), [1])


func test_levels_follow_the_own_average() -> void:
	_config.single_chance = 0.0
	var levels := {}
	for i in 80:
		for beast in _roll(_own([40, 61])):
			levels[beast.level] = true
	var seen := levels.keys()
	seen.sort()
	assert_eq(seen, [49, 50, 51, 52], "average 50.5, rounded 51, -2 to +1")


func test_a_lone_beast_is_stronger() -> void:
	_config.single_chance = 1.0
	_config.level_offset_min = 0
	_config.level_offset_max = 0
	assert_eq(_roll(_own([100, 100]))[0].level, 110)
	assert_eq(_roll(_own([3, 3]))[0].level, 4, "at least one level")
	assert_eq(_roll(_own([100]))[0].level, 100, "one against one is even")
	_config.outnumbered_bonus = 0.0
	assert_eq(_roll(_own([100, 100]))[0].level, 100)


func test_the_area_limits_the_level() -> void:
	_area.level_min = 15
	_area.level_max = 50
	for beast in _roll(_own([5, 5])):
		assert_eq(beast.level, 15)
	_config.single_chance = 1.0
	assert_eq(_roll(_own([49, 49]))[0].level, 50, "also with the bonus")


func test_every_species_of_the_area_appears_also_twice() -> void:
	_config.single_chance = 0.0
	var pairs := {}
	for i in 60:
		var beasts := _roll(_own([10, 10]))
		pairs["%s %s" % [beasts[0].species.id, beasts[1].species.id]] = true
	assert_eq(pairs.size(), 4)


func test_wild_beasts_can_have_ailments_and_are_complete() -> void:
	_genetics.wild_broken_chance = 0.6
	var beast := _roll(_own([30]))[0]
	assert_true(beast.get_defects().any(func(count: int) -> bool: return count > 0))
	assert_eq(beast.id, 0)
	assert_eq(beast.xp, XpRules.total_xp(beast.level, XpConfig.new()))
	assert_true(Sex.matches(beast.sex, beast.species))


func test_the_same_seed_gives_the_same_encounter() -> void:
	var first := _roll(_own([10, 10]))
	_rng.seed = 3
	var second := _roll(_own([10, 10]))
	assert_eq(first.size(), second.size())
	for index in first.size():
		assert_eq(first[index].species, second[index].species)
		assert_eq(first[index].level, second[index].level)
		assert_eq(first[index].get_ivs(), second[index].get_ivs())


func test_the_battle_setup() -> void:
	var own := _own([10, 12])
	var wild := _roll(own)
	var instinct: TrainerProfile = load(WildEncounter.INSTINCT_PATH)
	var setup := WildEncounter.to_battle_setup(_area, own, wild, instinct)
	assert_eq(DataValidator.validate_battle_setup(setup), [] as Array[String])
	assert_eq(setup.get_player_team(), 0)
	assert_same(setup.teams[0].members[1].beast, own[1])
	assert_same(setup.teams[1].members[0].beast, wild[0])
	assert_same(setup.wild_area, _area)
	var resolved := setup.resolved()
	assert_same(resolved.wild_area, _area)
	assert_same(resolved.teams[1].members[0].beast, wild[0], "the rolled beast fights")


func test_why_a_team_cannot_go() -> void:
	assert_ne(WildEncounter.team_problem([] as Array[BeastInstance]), "")
	var own := _own([10])
	own[0].loadout.assign(own[0].species.specials)
	assert_eq(WildEncounter.team_problem(own), "")
	own[0].loadout.resize(2)
	assert_string_contains(WildEncounter.team_problem(own), "needs 4 abilities")
	own[0].loadout.clear()
	assert_eq(WildEncounter.team_problem(own), "", "the default loadout")


func test_the_own_beasts_are_never_changed() -> void:
	var own := _own([10, 12])
	for beast in own:
		beast.genome = Genome.new()
		beast.id = 7
	var before := own.map(BeastSerializer.to_data)
	var wild := _roll(own)
	WildEncounter.to_battle_setup(_area, own, wild, null).resolved()
	assert_eq(own.map(BeastSerializer.to_data), before)
