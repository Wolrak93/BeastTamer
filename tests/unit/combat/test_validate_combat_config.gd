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
