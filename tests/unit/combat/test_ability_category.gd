extends GutTest
## Tests for AbilityData.Category (Combat model v2 spec §5.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Category = AbilityData.Category


func test_categories_in_data_order() -> void:
	assert_eq(Category.NONE, 0)
	assert_eq(Category.MELEE, 1)
	assert_eq(Category.RANGED, 2)
	assert_eq(Category.MENTAL, 3)


func test_new_ability_has_no_category() -> void:
	assert_eq(AbilityData.new().category, Category.NONE)


func test_fixture_ability_is_melee() -> void:
	assert_eq(Fx.ability().category, Category.MELEE)
