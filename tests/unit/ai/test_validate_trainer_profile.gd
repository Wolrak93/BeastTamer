extends GutTest
## Tests for DataValidator.validate_trainer_profile.


func _errors(profile: TrainerProfile) -> Array[String]:
	return DataValidator.validate_trainer_profile(profile)


func test_defaults_are_valid() -> void:
	assert_eq(_errors(TrainerProfile.new()), [] as Array[String])


func test_rejects_missing_id() -> void:
	var profile := TrainerProfile.new()
	profile.id = &""
	assert_eq(_errors(profile).size(), 1)


func test_rejects_non_positive_decision_interval() -> void:
	var profile := TrainerProfile.new()
	profile.decision_interval = 0.0
	assert_eq(_errors(profile).size(), 1)


func test_rejects_negative_reaction_delay() -> void:
	var profile := TrainerProfile.new()
	profile.reaction_delay = -0.1
	assert_eq(_errors(profile).size(), 1)


func test_rejects_chances_outside_zero_to_one() -> void:
	var profile := TrainerProfile.new()
	profile.decision_quality = 1.1
	profile.special_chance = -0.1
	profile.dodge_chance = 2.0
	profile.low_hp_fraction = -0.5
	assert_eq(_errors(profile).size(), 4)


func test_rejects_missing_stance_ids_when_managing_stances() -> void:
	var profile := TrainerProfile.new()
	profile.melee_stance = &""
	profile.ranged_stance = &""
	profile.low_hp_stance = &""
	assert_eq(_errors(profile).size(), 3)
	profile.manage_stances = false
	assert_eq(_errors(profile), [] as Array[String])
