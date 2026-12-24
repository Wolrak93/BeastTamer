extends GutTest
## Tests for random enemies as strong as the own team (New game spec §7.2, §7.3).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## A species whose nine base values are all [param value].
func _strong(id: StringName, value: int) -> BeastSpeciesData:
	var species := Fx.species_with_pool(id, 6, 4)
	for stat: String in [
		"hp",
		"strength",
		"toughness",
		"precision",
		"agility",
		"willpower",
		"resolve",
		"speed",
		"reflex"
	]:
		species.set("base_" + stat, value)
	return species


## The ids of the enemies drawn for [param own] from two weak and two strong species.
func _drawn_enemies(own: Array, count: int, seed_value: int) -> Array:
	var roster := [_strong(&"w1", 30), _strong(&"w2", 36), _strong(&"s1", 100), _strong(&"s2", 95)]
	var enemy := TeamSetup.new()
	enemy.trainer = TrainerProfile.new()
	for i in count:
		enemy.members.append(TeamMember.random_pick())
	var setup := Fx.battle_setup([TeamSetup.from_species(own), enemy])
	var resolved := setup.resolved(roster, _rng(seed_value), null, null, null, 0.35)
	return resolved.teams[1].members.map(func(m: TeamMember) -> String: return m.species.id)


func test_random_enemies_are_as_strong_as_the_own_beasts() -> void:
	var weak := _strong(&"own_weak", 33)
	var strong := _strong(&"own_strong", 100)
	for seed_value in 30:
		var solo := _drawn_enemies([weak], 2, seed_value)
		solo.sort()
		assert_eq(solo, ["w1", "w2"], "one yardstick for both, nobody twice")
		var mixed := _drawn_enemies([weak, strong], 2, seed_value)
		assert_has(["w1", "w2"], mixed[0])
		assert_has(["s1", "s2"], mixed[1])


func test_a_fitting_species_repeats_rather_than_a_wrong_one_joins() -> void:
	var drawn := _drawn_enemies([_strong(&"own_weak", 33)], 3, 1)
	assert_eq(drawn.size(), 3)
	assert_eq(drawn.filter(func(id: String) -> bool: return id in ["s1", "s2"]), [])


func test_without_a_fitting_species_anyone_is_drawn() -> void:
	assert_eq(_drawn_enemies([_strong(&"giant", 250)], 1, 1).size(), 1)


func test_with_random_enemies_replaces_only_the_enemy() -> void:
	var trainer := TrainerProfile.new()
	var setup := Fx.battle_setup([Fx.team_setup(2), Fx.team_setup(2, trainer)])
	var copy := setup.with_random_enemies(1)
	assert_same(copy.teams[0], setup.teams[0])
	assert_same(copy.teams[1].trainer, trainer)
	assert_true(copy.teams[1].members[0].random)
	assert_null(copy.teams[1].members[1])
	assert_false(setup.teams[1].members[0].random, "the setup itself stays untouched")
