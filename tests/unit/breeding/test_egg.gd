extends GutTest
## Tests for Egg: remaining time and parents (Breeding spec §7).

var _config := GeneticsConfig.new()


func _egg(laid_at: int) -> Egg:
	var child := BeastInstance.new()
	child.mother_id = 4
	child.father_id = 7
	return Egg.new(child, laid_at)


func test_the_remaining_time_runs_down_to_0() -> void:
	var egg := _egg(1000)
	assert_eq(egg.remaining_seconds(1000, _config), 3600)
	assert_eq(egg.remaining_seconds(1600, _config), 3000)
	assert_eq(egg.remaining_seconds(4600, _config), 0)
	assert_eq(egg.remaining_seconds(999999, _config), 0)


func test_it_is_ready_after_the_incubation() -> void:
	var egg := _egg(1000)
	assert_false(egg.is_ready(4599, _config))
	assert_true(egg.is_ready(4600, _config))


func test_a_clock_set_back_never_shows_more_than_the_incubation() -> void:
	assert_eq(_egg(5000).remaining_seconds(1000, _config), 3600)


func test_the_parents_are_those_of_the_child() -> void:
	assert_eq(_egg(0).get_parent_ids(), [4, 7] as Array[int])
