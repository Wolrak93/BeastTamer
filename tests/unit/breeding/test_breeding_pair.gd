extends GutTest
## Tests for BreedingPair, the picks on the breeding screen (Breeding spec §3.3, §9.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const P = BreedingRules.Problem
const NOBODY: Array[int] = []

var _pair: BreedingPair
var _dragon: BeastInstance
var _fish: BeastInstance
var _robot: BeastInstance
var _rock: BeastInstance


func before_each() -> void:
	_pair = BreedingPair.new()
	var beasts := (
		Fx.save_of(["glutschwinge", "gezeitenschlund", "funkenwerk", "felsbrecher"], []).collection
	)
	_dragon = beasts.find(1)
	_fish = beasts.find(2)
	_robot = beasts.find(3)
	_rock = beasts.find(4)
	_dragon.sex = Sex.Type.MALE
	_fish.sex = Sex.Type.FEMALE


func test_a_click_picks_and_a_second_click_drops() -> void:
	_pair.toggle(_dragon)
	assert_same(_pair.first, _dragon)
	assert_false(_pair.is_complete())
	_pair.toggle(_fish)
	assert_true(_pair.is_complete())
	_pair.toggle(_fish)
	assert_null(_pair.second)
	_pair.toggle(_dragon)
	assert_null(_pair.first)


func test_dropping_the_first_moves_the_second_up() -> void:
	_pair.toggle(_dragon)
	_pair.toggle(_fish)
	_pair.toggle(_dragon)
	assert_same(_pair.first, _fish)
	assert_null(_pair.second)


func test_a_third_beast_replaces_the_second() -> void:
	_pair.toggle(_dragon)
	_pair.toggle(_fish)
	_pair.toggle(_robot)
	assert_same(_pair.first, _dragon)
	assert_same(_pair.second, _robot)


func test_only_bound_beasts_are_blocked_before_the_first_pick() -> void:
	assert_eq(_pair.problem_of(_dragon, NOBODY), P.NONE)
	assert_eq(_pair.problem_of(_dragon, [1]), P.BOUND)


func test_others_must_fit_the_first() -> void:
	_pair.toggle(_dragon)
	assert_eq(_pair.problem_of(_dragon, NOBODY), P.NONE, "a picked beast can be dropped")
	assert_eq(_pair.problem_of(_fish, NOBODY), P.NONE)
	assert_eq(_pair.problem_of(_rock, NOBODY), P.NO_COMMON_GROUP)
	_fish.sex = Sex.Type.MALE
	assert_eq(_pair.problem_of(_fish, NOBODY), P.SAME_SEX)


func test_roles() -> void:
	assert_null(_pair.get_mother())
	_pair.toggle(_dragon)
	assert_null(_pair.get_mother())
	_pair.toggle(_fish)
	assert_same(_pair.get_mother(), _fish)
	assert_same(_pair.get_father(), _dragon)
	assert_false(_pair.can_swap())


func test_two_genderless_beasts_can_swap_roles() -> void:
	_pair.toggle(_robot)
	_pair.toggle(_rock)
	assert_true(_pair.can_swap())
	assert_same(_pair.get_mother(), _robot)
	_pair.swap()
	assert_same(_pair.get_mother(), _rock)
	assert_same(_pair.get_father(), _robot)


func test_related() -> void:
	_pair.toggle(_dragon)
	_pair.toggle(_fish)
	assert_false(_pair.is_related())
	_fish.mother_id = _dragon.id
	assert_true(_pair.is_related())


func test_clear() -> void:
	_pair.toggle(_dragon)
	_pair.toggle(_fish)
	_pair.clear()
	assert_null(_pair.first)
	assert_null(_pair.second)
	assert_eq(_pair.get_ids(), NOBODY)
