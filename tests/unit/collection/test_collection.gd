extends GutTest
## Tests for Collection (Individual beasts spec §6.2).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _beast(beast_id: int = 0) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.species = Fx.species()
	beast.id = beast_id
	return beast


func test_starts_empty_with_id_1() -> void:
	var collection := Collection.new()
	assert_eq(collection.size(), 0)
	assert_eq(collection.get_next_id(), 1)
	assert_true(collection.get_beasts().is_empty())


func test_add_hands_out_increasing_ids() -> void:
	var collection := Collection.new()
	var first := _beast()
	var second := _beast()
	assert_eq(collection.add(first), 1)
	assert_eq(collection.add(second), 2)
	assert_eq(first.id, 1)
	assert_eq(second.id, 2)
	assert_eq(collection.size(), 2)
	assert_eq(collection.get_next_id(), 3)


func test_ids_are_never_reused_after_a_release() -> void:
	var collection := Collection.new()
	collection.add(_beast())
	var second := _beast()
	collection.add(second)
	assert_true(collection.remove(second.id))
	assert_eq(collection.add(_beast()), 3)


func test_starts_at_a_given_next_id() -> void:
	var collection := Collection.new(17)
	assert_eq(collection.add(_beast()), 17)


func test_a_next_id_below_1_starts_at_1() -> void:
	assert_eq(Collection.new(0).get_next_id(), 1)
	assert_eq(Collection.new(-5).get_next_id(), 1)


func test_a_beast_with_an_id_keeps_it_and_later_ids_start_above() -> void:
	var collection := Collection.new()
	assert_eq(collection.add(_beast(8)), 8)
	assert_eq(collection.add(_beast()), 9)


func test_a_taken_id_is_refused() -> void:
	var collection := Collection.new()
	collection.add(_beast(4))
	assert_eq(collection.add(_beast(4)), 0)
	assert_eq(collection.size(), 1)


func test_the_same_beast_is_not_added_twice() -> void:
	var collection := Collection.new()
	var beast := _beast()
	collection.add(beast)
	assert_eq(collection.add(beast), 0)
	assert_eq(collection.size(), 1)


func test_find_and_remove() -> void:
	var collection := Collection.new()
	var beast := _beast()
	collection.add(beast)
	assert_same(collection.find(beast.id), beast)
	assert_null(collection.find(99))
	assert_true(collection.remove(beast.id))
	assert_false(collection.remove(beast.id))
	assert_null(collection.find(beast.id))


func test_get_beasts_returns_a_copy_in_adding_order() -> void:
	var collection := Collection.new()
	var first := _beast()
	var second := _beast()
	collection.add(first)
	collection.add(second)
	var beasts := collection.get_beasts()
	assert_eq(beasts, [first, second] as Array[BeastInstance])
	beasts.clear()
	assert_eq(collection.size(), 2)
