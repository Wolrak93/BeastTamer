extends GutTest
## Tests for Kinship (Breeding spec §3.4).

var _next_id := 1


func before_each() -> void:
	_next_id = 1


## A beast with the next id; a child of [param mother] and [param father] when they are given.
func _beast(mother: BeastInstance = null, father: BeastInstance = null) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.id = _next_id
	_next_id += 1
	if mother != null:
		Kinship.set_parents(beast, mother, father)
	return beast


func test_set_parents_fills_parents_and_grandparents() -> void:
	var mother := _beast(_beast(), _beast())  # 1 and 2 are created first, the mother is 3
	var father := _beast(_beast(), _beast())  # 4 and 5, the father is 6
	var child := _beast(mother, father)
	assert_eq(child.mother_id, mother.id)
	assert_eq(child.father_id, father.id)
	assert_eq(
		child.grandparent_ids,
		[mother.mother_id, mother.father_id, father.mother_id, father.father_id] as Array[int]
	)


func test_unknown_ancestors_are_never_shared() -> void:
	assert_false(Kinship.are_related(_beast(), _beast()))


func test_parent_and_grandparent() -> void:
	var grandmother := _beast()
	var mother := _beast(grandmother, _beast())
	var child := _beast(mother, _beast())
	assert_true(Kinship.are_related(child, mother))
	assert_true(Kinship.are_related(mother, child), "in both directions")
	assert_true(Kinship.are_related(child, grandmother))


func test_siblings_and_half_siblings() -> void:
	var mother := _beast()
	var father := _beast()
	var first := _beast(mother, father)
	assert_true(Kinship.are_related(first, _beast(mother, father)))
	assert_true(Kinship.are_related(first, _beast(mother, _beast())))


func test_aunt_and_first_cousin() -> void:
	var grandmother := _beast()
	var grandfather := _beast()
	var mother := _beast(grandmother, grandfather)
	var aunt := _beast(grandmother, grandfather)
	var child := _beast(mother, _beast())
	var cousin := _beast(aunt, _beast())
	assert_true(Kinship.are_related(child, aunt))
	assert_true(Kinship.are_related(child, cousin))


func test_the_parents_of_a_child_are_not_related_through_it() -> void:
	var mother := _beast()
	var father := _beast()
	_beast(mother, father)
	assert_false(Kinship.are_related(mother, father))


func test_second_cousins_do_not_count() -> void:
	var root := _beast()
	var other_root := _beast()
	var left := _beast(_beast(_beast(root, other_root), _beast()), _beast())
	var right := _beast(_beast(_beast(root, other_root), _beast()), _beast())
	assert_false(Kinship.are_related(left, right))


func test_the_parents_are_named() -> void:
	var collection := Collection.new()
	var mother := BeastInstance.new()
	mother.nickname = "Glut"
	collection.add(mother)
	var child := BeastInstance.new()
	assert_eq(Kinship.describe_parents(child, collection), "Parents: unknown")
	child.mother_id = mother.id
	child.father_id = 77
	assert_eq(Kinship.describe_parents(child, collection), "Mother: Glut · Father: released")
