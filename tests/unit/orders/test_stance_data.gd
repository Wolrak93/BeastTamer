extends GutTest
## Tests for StanceData and the shipped stances (design spec §3.1).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Mode = StanceData.MovementMode

const STANCE_IDS: Array[StringName] = [
	&"balanced", &"keep_distance", &"seek_melee", &"evasive", &"reckless", &"protect_partner"
]


func test_default_stance_is_balanced_and_neutral() -> void:
	var s := StanceData.new()
	assert_eq(s.movement_mode, Mode.ATTACK_RANGE)
	assert_eq(s.attack_rate_multiplier, 1.0)
	assert_eq(s.damage_dealt_multiplier, 1.0)
	assert_eq(s.damage_taken_multiplier, 1.0)
	assert_eq(s.dodge_chance_multiplier, 1.0)


func test_all_six_stances_ship_as_data() -> void:
	for id in STANCE_IDS:
		var s := Fx.stance(id)
		assert_not_null(s, "missing stance %s" % id)
		if s:
			assert_eq(s.id, id)
			assert_ne(s.display_name, "")


func test_movement_modes_match_spec() -> void:
	assert_eq(Fx.stance(&"balanced").movement_mode, Mode.ATTACK_RANGE)
	assert_eq(Fx.stance(&"keep_distance").movement_mode, Mode.KEEP_AWAY)
	assert_eq(Fx.stance(&"seek_melee").movement_mode, Mode.CLOSE_IN)
	assert_eq(Fx.stance(&"evasive").movement_mode, Mode.ATTACK_RANGE)
	assert_eq(Fx.stance(&"reckless").movement_mode, Mode.CLOSE_IN)
	assert_eq(Fx.stance(&"protect_partner").movement_mode, Mode.GUARD)


func test_reckless_modifiers_match_spec() -> void:
	var s := Fx.stance(&"reckless")
	assert_eq(s.attack_rate_multiplier, 1.3)
	assert_eq(s.damage_dealt_multiplier, 1.2)
	assert_eq(s.damage_taken_multiplier, 1.15)
	assert_lt(s.dodge_chance_multiplier, 0.5)


func test_evasive_attacks_less_and_dodges_more() -> void:
	var s := Fx.stance(&"evasive")
	assert_eq(s.attack_rate_multiplier, 0.6)
	assert_gt(s.dodge_chance_multiplier, 1.5)


func test_shipped_stances_are_valid() -> void:
	for id in STANCE_IDS:
		assert_eq(DataValidator.validate_stance(Fx.stance(id)), [] as Array[String], id)


func test_validator_rejects_non_positive_multipliers() -> void:
	var s := StanceData.new()
	s.attack_rate_multiplier = 0.0
	var errors := DataValidator.validate_stance(s)
	assert_true(errors.any(func(e: String) -> bool: return e.contains("attack_rate")))


func test_setting_stance_applies_damage_modifiers() -> void:
	var b := Fx.beast()
	b.set_stance(Fx.stance(&"reckless"))
	assert_eq(b.stance.id, &"reckless")
	assert_almost_eq(b.get_damage_dealt_multiplier(), 1.2, 0.0001)
	assert_almost_eq(b.get_damage_taken_multiplier(), 1.15, 0.0001)


func test_new_beast_starts_balanced() -> void:
	assert_eq(Fx.beast().stance.movement_mode, Mode.ATTACK_RANGE)
