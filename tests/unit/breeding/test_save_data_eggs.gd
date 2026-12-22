extends GutTest
## Tests for the eggs of a save: bound parents, hatching, the clock (Breeding spec §7).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _config := GeneticsConfig.new()
var _save: SaveData
var _egg: Egg


func before_each() -> void:
	_save = Fx.save_of(["funkenwerk", "felsbrecher", "dornranke"], [1, 0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	_egg = Breeding.breed(
		_save.collection.find(1),
		_save.collection.find(2),
		_save.get_bound_ids(),
		1000,
		rng,
		StatConfig.new(),
		XpConfig.new(),
		_config
	)
	_save.eggs.append(_egg)


func test_the_parents_are_bound() -> void:
	assert_eq(_save.get_bound_ids(), [1, 2] as Array[int])
	assert_true(_save.is_bound(1))
	assert_true(_save.is_bound(2))
	assert_false(_save.is_bound(3))
	assert_false(_save.is_bound(0), "0 is an unknown parent")


func test_a_bound_parent_cannot_be_released() -> void:
	assert_false(_save.release(2))
	assert_not_null(_save.collection.find(2))


func test_an_egg_does_not_hatch_early() -> void:
	assert_null(_save.hatch(_egg, 4599, _config))
	assert_eq(_save.eggs.size(), 1)
	assert_eq(_save.collection.size(), 3)


func test_hatching_adds_the_child_and_frees_the_parents() -> void:
	var child := _save.hatch(_egg, 4600, _config)
	assert_same(child, _egg.child)
	assert_eq(child.id, 4)
	assert_same(_save.collection.find(4), child)
	assert_eq(_save.eggs.size(), 0)
	assert_false(_save.is_bound(1))
	assert_true(_save.release(2))


func test_an_egg_hatches_only_once() -> void:
	_save.hatch(_egg, 4600, _config)
	assert_null(_save.hatch(_egg, 4600, _config))
	assert_eq(_save.collection.size(), 4)


func test_an_egg_without_its_parents_still_hatches() -> void:
	_save.collection.remove(1)
	_save.collection.remove(2)
	assert_not_null(_save.hatch(_egg, 4600, _config))


func test_a_clock_set_back_restarts_the_incubation() -> void:
	assert_false(_save.sync_egg_clocks(1000))
	assert_eq(_egg.laid_at, 1000)
	assert_true(_save.sync_egg_clocks(400))
	assert_eq(_egg.laid_at, 400)
	assert_true(_egg.is_ready(4000, _config))
