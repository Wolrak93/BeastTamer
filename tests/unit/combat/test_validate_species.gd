extends GutTest
## Tests for DataValidator.validate_species (design spec §5.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type


func _assert_error(errors: Array[String], fragment: String) -> void:
	var found := errors.any(func(e: String) -> bool: return e.containsn(fragment))
	assert_true(found, "expected an error containing '%s', got %s" % [fragment, errors])


func test_valid_species_passes() -> void:
	assert_eq(DataValidator.validate_species(Fx.species()), [] as Array[String])


func test_species_needs_at_least_one_creature_type() -> void:
	var s := Fx.species()
	s.creature_types.clear()
	_assert_error(DataValidator.validate_species(s), "creature type")


func test_species_has_at_most_two_creature_types() -> void:
	var s := Fx.species([Fx.creature_type(&"a"), Fx.creature_type(&"b"), Fx.creature_type(&"c")])
	_assert_error(DataValidator.validate_species(s), "creature type")


func test_species_creature_types_are_distinct() -> void:
	var t := Fx.creature_type(&"a")
	_assert_error(DataValidator.validate_species(Fx.species([t, t])), "duplicate")


func test_species_stats_must_be_positive() -> void:
	for stat in ["max_hp", "attack", "defense", "move_speed"]:
		var s := Fx.species()
		s.set(stat, 0.0)
		_assert_error(DataValidator.validate_species(s), stat)


func test_species_reflex_between_zero_and_one() -> void:
	var s := Fx.species()
	s.reflex = 1.5
	_assert_error(DataValidator.validate_species(s), "reflex")


func test_species_model_scale_must_be_positive() -> void:
	var s := Fx.species()
	s.model_scale = 0.0
	_assert_error(DataValidator.validate_species(s), "model_scale")


func test_species_needs_basic_attack() -> void:
	var s := Fx.species()
	s.basic_attack = null
	_assert_error(DataValidator.validate_species(s), "basic_attack")


func test_species_basic_attack_must_deal_damage() -> void:
	var s := Fx.species()
	s.basic_attack = Fx.ability(&"basic", [], 0.0)
	_assert_error(DataValidator.validate_species(s), "basic_attack")


func test_species_has_at_most_four_specials() -> void:
	var s := Fx.species()
	for i in 5:
		s.specials.append(Fx.ability(StringName("s%d" % i)))
	_assert_error(DataValidator.validate_species(s), "specials")


func test_species_reports_invalid_special() -> void:
	var s := Fx.species()
	s.specials.append(Fx.ability(&"broken", [D.FIRE], 10.0, 0.0))
	_assert_error(DataValidator.validate_species(s), "broken")


func test_species_ability_ids_are_unique() -> void:
	var s := Fx.species()
	s.specials.append(Fx.ability(&"same"))
	s.specials.append(Fx.ability(&"same"))
	_assert_error(DataValidator.validate_species(s), "duplicate")


func test_pool_may_hold_six_abilities() -> void:
	var s := Fx.species_with_pool(&"test_beast", BeastSpeciesData.MAX_POOL, 4)
	assert_eq(DataValidator.validate_species(s), [] as Array[String])


func test_pool_holds_at_most_six_abilities() -> void:
	var s := Fx.species_with_pool(&"test_beast", BeastSpeciesData.MAX_POOL + 1)
	_assert_error(DataValidator.validate_species(s), "ability_pool")


func test_specials_must_come_from_the_pool() -> void:
	var s := Fx.species_with_pool(&"test_beast", 2)
	s.specials.append(Fx.ability(&"outsider"))
	_assert_error(DataValidator.validate_species(s), "outsider")


func test_pool_abilities_are_distinct() -> void:
	var s := Fx.species_with_pool(&"test_beast", 1)
	s.ability_pool.append(s.ability_pool[0])
	_assert_error(DataValidator.validate_species(s), "duplicate")


func test_pool_rejects_empty_slots() -> void:
	var s := Fx.species_with_pool(&"test_beast", 1)
	s.ability_pool.append(null)
	_assert_error(DataValidator.validate_species(s), "empty slot")


func test_pool_abilities_are_validated() -> void:
	var s := Fx.species_with_pool(&"test_beast", 1)
	s.ability_pool[0].cooldown = 0.0
	_assert_error(DataValidator.validate_species(s), "cooldown")


func test_species_base_values_between_1_and_255() -> void:
	var s := Fx.species()
	s.base_strength = 0
	_assert_error(DataValidator.validate_species(s), "Strength")
	s = Fx.species()
	s.base_hp = 256
	_assert_error(DataValidator.validate_species(s), "HP")
