extends GutTest
## Tests for SaveData.is_in_team and SaveData.release (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData


func before_each() -> void:
	_save = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [1, 0])


func test_is_in_team() -> void:
	assert_true(_save.is_in_team(1))
	assert_false(_save.is_in_team(2))
	assert_false(_save.is_in_team(0), "0 marks an empty slot, never a beast")


func test_release_removes_a_beast_outside_the_team() -> void:
	assert_true(_save.release(2))
	assert_null(_save.collection.find(2))
	assert_eq(_save.collection.size(), 2)


func test_release_refuses_a_team_member() -> void:
	assert_false(_save.release(1))
	assert_not_null(_save.collection.find(1))


func test_release_refuses_an_unknown_id() -> void:
	assert_false(_save.release(99))
	assert_eq(_save.collection.size(), 3)


func test_ids_keep_counting_up_after_a_release() -> void:
	_save.release(3)
	var stat_config := load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	var xp_config := load(XpConfig.PATH) as XpConfig
	var species := load("res://data/species/dornranke.tres") as BeastSpeciesData
	var beast := BeastInstance.create(
		species, 5, RandomNumberGenerator.new(), stat_config, xp_config
	)
	assert_eq(_save.collection.add(beast), 4)
