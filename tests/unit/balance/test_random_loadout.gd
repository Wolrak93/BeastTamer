extends GutTest
## Tests for RandomLoadout: random loadouts for the balance run (Cycle 2 spec §9).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _rng(rng_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	return rng


func test_draws_max_specials_distinct_pool_abilities() -> void:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	var loadout := RandomLoadout.draw(species, _rng(1))
	assert_eq(loadout.size(), BeastSpeciesData.MAX_SPECIALS)
	for ability in loadout:
		assert_has(species.ability_pool, ability)
		assert_eq(loadout.count(ability), 1, "no ability twice")


func test_a_small_pool_is_taken_whole() -> void:
	var species := Fx.species_with_pool(&"alpha", 3, 3)
	var loadout := RandomLoadout.draw(species, _rng(1))
	assert_eq(loadout.size(), 3)
	for ability in species.ability_pool:
		assert_has(loadout, ability)


func test_without_a_pool_the_default_loadout_is_copied() -> void:
	var species := Fx.species()
	species.specials.assign([Fx.ability(&"one"), Fx.ability(&"two")])
	var loadout := RandomLoadout.draw(species, _rng(1))
	assert_eq(loadout, species.specials)
	loadout.clear()
	assert_eq(species.specials.size(), 2, "the species keeps its default loadout")


func test_the_pool_is_left_unchanged() -> void:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	var before := species.ability_pool.duplicate()
	RandomLoadout.draw(species, _rng(3))
	assert_eq(species.ability_pool, before)


func test_every_pool_ability_gets_drawn_sometimes() -> void:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	var rng := _rng(7)
	var counts := {}
	for i in 60:
		for ability in RandomLoadout.draw(species, rng):
			counts[ability.id] = counts.get(ability.id, 0) + 1
	assert_eq(counts.size(), 6, "every ability appears")
	for id: StringName in counts:
		assert_lt(counts[id], 60, "%s is not always drawn" % id)


func test_the_same_seed_draws_the_same_loadout() -> void:
	var species := Fx.species_with_pool(&"alpha", 6, 4)
	assert_eq(RandomLoadout.draw(species, _rng(5)), RandomLoadout.draw(species, _rng(5)))
