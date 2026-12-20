extends GutTest
## Tests for CollectionTeam (Individual beasts spec §8.3).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData


func before_each() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	_save = SaveData.new()
	var species := Fx.species_with_pool(&"kin", 6, 4)
	for level in [4, 9, 30]:
		var beast := BeastInstance.create(species, level, rng, StatConfig.new(), XpConfig.new())
		_save.collection.add(beast)


## A selection whose own slots hold [param beasts] (BeastInstance or null).
func _selection(beasts: Array) -> TeamSelection:
	var setup := Fx.battle_setup(
		[Fx.team_setup(beasts.size()), Fx.team_setup(1, TrainerProfile.new())]
	)
	return TeamSelection.from_setup(setup, null, 128, beasts)


func test_beasts_of_follows_the_saved_team() -> void:
	_save.team.assign([3, 0, 1])
	var beasts := CollectionTeam.beasts_of(_save, 3)
	assert_same(beasts[0], _save.collection.find(3))
	assert_null(beasts[1])
	assert_same(beasts[2], _save.collection.find(1))


func test_beasts_of_pads_and_cuts_to_the_slot_count() -> void:
	_save.team.assign([2, 77])
	assert_eq(CollectionTeam.beasts_of(_save, 3), [_save.collection.find(2), null, null])
	assert_eq(CollectionTeam.beasts_of(_save, 1).size(), 1)


func test_ids_of_lists_the_own_slots() -> void:
	var selection := _selection([_save.collection.find(2), null])
	assert_eq(CollectionTeam.ids_of(selection), [2, 0] as Array[int])


func test_average_level_rounds() -> void:
	var selection := _selection([_save.collection.find(1), _save.collection.find(2)])
	assert_eq(CollectionTeam.average_level(selection), 7, "(4 + 9) / 2 = 6.5")
	assert_eq(CollectionTeam.average_level(_selection([null, null])), 0)
