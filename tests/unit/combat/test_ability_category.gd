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


func _assert_error(errors: Array[String], fragment: String) -> void:
	var found := errors.any(func(e: String) -> bool: return e.containsn(fragment))
	assert_true(found, "expected an error containing '%s', got %s" % [fragment, errors])


func test_damaging_ability_needs_a_category() -> void:
	var a := Fx.ability()
	a.category = Category.NONE
	_assert_error(DataValidator.validate_ability(a), "category")


func test_non_damaging_ability_needs_no_category() -> void:
	var a := Fx.ability(&"taunt", [], 0.0)
	a.category = Category.NONE
	assert_eq(DataValidator.validate_ability(a), [] as Array[String])


func test_projectile_is_never_melee() -> void:
	var a := Fx.ability()
	a.shape = AbilityData.Shape.PROJECTILE
	a.projectile_speed = 10.0
	_assert_error(DataValidator.validate_ability(a), "projectile")
	a.category = Category.RANGED
	assert_eq(DataValidator.validate_ability(a), [] as Array[String])


func test_damaging_dash_is_always_melee() -> void:
	var a := Fx.ability()
	a.shape = AbilityData.Shape.DASH
	a.category = Category.MENTAL
	_assert_error(DataValidator.validate_ability(a), "dash")
	a.category = Category.MELEE
	assert_eq(DataValidator.validate_ability(a), [] as Array[String])
