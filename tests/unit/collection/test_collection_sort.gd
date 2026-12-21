extends GutTest
## Tests for CollectionSort, the collection list order (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData


func before_each() -> void:
	# Ids 1–4: Glutschwinge, Felsbrecher, Dornranke, Glutschwinge.
	_save = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke", "glutschwinge"], [])
	_save.collection.find(1).level = 9
	_save.collection.find(2).level = 30
	_save.collection.find(3).level = 9
	_save.collection.find(4).level = 9


func _ids(beasts: Array[BeastInstance]) -> Array:
	return beasts.map(func(beast: BeastInstance) -> int: return beast.id)


func test_by_level_puts_the_highest_first_then_species_then_id() -> void:
	var sorted := CollectionSort.sorted(_save.collection.get_beasts(), CollectionSort.Order.LEVEL)
	assert_eq(_ids(sorted), [2, 3, 1, 4])


func test_by_species_sorts_names_then_highest_level_then_id() -> void:
	_save.collection.find(4).level = 12
	var sorted := CollectionSort.sorted(_save.collection.get_beasts(), CollectionSort.Order.SPECIES)
	assert_eq(_ids(sorted), [3, 2, 4, 1])


func test_sorting_leaves_the_input_alone() -> void:
	var beasts := _save.collection.get_beasts()
	CollectionSort.sorted(beasts, CollectionSort.Order.LEVEL)
	assert_eq(_ids(beasts), [1, 2, 3, 4])
