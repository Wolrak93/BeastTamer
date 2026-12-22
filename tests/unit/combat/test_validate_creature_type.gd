extends GutTest
## Tests for DataValidator.validate_creature_type (design spec §5.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type


func _assert_error(errors: Array[String], fragment: String) -> void:
	var found := errors.any(func(e: String) -> bool: return e.containsn(fragment))
	assert_true(found, "expected an error containing '%s', got %s" % [fragment, errors])


func test_valid_creature_type_passes() -> void:
	var t := Fx.creature_type(&"rock", [D.BLUDGEONING], [D.FIRE], [D.SONIC], [D.POISON])
	assert_eq(DataValidator.validate_creature_type(t), [] as Array[String])


func test_creature_type_needs_id() -> void:
	_assert_error(DataValidator.validate_creature_type(Fx.creature_type(&"")), "id")


func test_resist_and_vulnerable_contradict() -> void:
	var t := Fx.creature_type(&"x", [], [D.FIRE], [D.FIRE])
	_assert_error(DataValidator.validate_creature_type(t), "fire")


func test_resist_and_immune_contradict() -> void:
	var t := Fx.creature_type(&"y", [], [D.COLD], [], [D.COLD])
	_assert_error(DataValidator.validate_creature_type(t), "cold")


func test_duplicate_entries_are_rejected() -> void:
	var t := Fx.creature_type(&"z", [], [D.ACID, D.ACID])
	_assert_error(DataValidator.validate_creature_type(t), "duplicate")


func test_a_breeding_group_is_required() -> void:
	var t := Fx.creature_type(&"x")
	t.breeding_group = CreatureTypeData.BreedingGroup.NONE
	_assert_error(DataValidator.validate_creature_type(t), "breeding group")


func test_shipped_creature_types_are_valid() -> void:
	var dir := "res://data/creature_types/"
	for file in DirAccess.get_files_at(dir):
		if not file.ends_with(".tres"):
			continue
		var t := load(dir + file) as CreatureTypeData
		assert_eq(DataValidator.validate_creature_type(t), [] as Array[String], file)
