extends GutTest
## Tests for Combatant (Combat model v2 spec §8.2, Individual beasts spec §7.1).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _values(value: int) -> Array[int]:
	var values: Array[int] = []
	values.resize(Stat.Type.size())
	values.fill(value)
	return values


func test_defaults_to_default_level_and_placeholders() -> void:
	var combatant := Combatant.new(Fx.species())
	assert_eq(combatant.level, 0)
	assert_true(combatant.ivs.is_empty())
	assert_true(combatant.training.is_empty())


func test_holds_level_ivs_and_training() -> void:
	var combatant := Combatant.new(Fx.species(), 40, _values(31), _values(5))
	assert_eq(combatant.level, 40)
	assert_eq(combatant.ivs, _values(31))
	assert_eq(combatant.training, _values(5))


func test_keeps_its_own_copies() -> void:
	var ivs := _values(31)
	var training := _values(5)
	var combatant := Combatant.new(Fx.species(), 40, ivs, training)
	ivs[0] = 0
	training[0] = 0
	assert_eq(combatant.ivs[0], 31)
	assert_eq(combatant.training[0], 5)
