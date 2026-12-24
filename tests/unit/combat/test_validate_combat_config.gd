extends GutTest
## Tests for DataValidator.validate_combat_config.


func test_defaults_are_valid() -> void:
	assert_eq(DataValidator.validate_combat_config(CombatConfig.new()), [] as Array[String])


func test_rejects_non_positive_dodge_cooldown() -> void:
	var config := CombatConfig.new()
	config.auto_dodge_cooldown = 0.0
	assert_eq(DataValidator.validate_combat_config(config).size(), 1)


func test_rejects_negative_invulnerability() -> void:
	var config := CombatConfig.new()
	config.dodge_invulnerability = -0.1
	assert_eq(DataValidator.validate_combat_config(config).size(), 1)


func test_rejects_non_positive_dodge_now_values() -> void:
	var config := CombatConfig.new()
	config.dodge_now_cooldown = 0.0
	config.dodge_distance = 0.0
	assert_eq(DataValidator.validate_combat_config(config).size(), 2)


func test_rejects_invalid_focus_values() -> void:
	var config := CombatConfig.new()
	config.focus_capacity = 0.0
	config.focus_recharge_rate = -1.0
	config.focus_time_scale = 1.5
	config.focus_min_to_start = 10.0
	assert_eq(DataValidator.validate_combat_config(config).size(), 4)


func test_rejects_negative_battle_countdown() -> void:
	var config := CombatConfig.new()
	config.battle_countdown = -1.0
	assert_eq(DataValidator.validate_combat_config(config).size(), 1)


func test_heal_decay_defaults_to_five_percent_per_use() -> void:
	assert_almost_eq(CombatConfig.new().heal_decay, 0.95, 0.0001)


func test_heal_decay_must_be_in_zero_to_one() -> void:
	for value: float in [0.0, -0.5, 1.01]:
		var config := CombatConfig.new()
		config.heal_decay = value
		assert_eq(DataValidator.validate_combat_config(config).size(), 1, str(value))


func test_heal_decay_of_one_is_rejected() -> void:
	var config := CombatConfig.new()
	config.heal_decay = 1.0
	assert_eq(DataValidator.validate_combat_config(config).size(), 1)


func test_rejects_a_negative_strength_range() -> void:
	var config := CombatConfig.new()
	config.random_strength_range = -0.1
	assert_eq(DataValidator.validate_combat_config(config).size(), 1)
