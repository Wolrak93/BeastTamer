extends GutTest
## Tests for AbilityInfo: the team select info box text (Cycle 2 spec §4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const A = preload("res://core/combat/ability_data.gd")

var _chart := TypeChart.new(TypeConfig.new())


func _ability(shape: A.Shape, effect: A.Effect = A.Effect.NONE) -> AbilityData:
	var ability := Fx.ability(&"jab", [D.FIRE, D.SLASHING], 30.0, 8.0)
	ability.display_name = "Flame Jab"
	ability.shape = shape
	ability.effect = effect
	return ability


func test_describe_lists_name_types_shape_and_numbers() -> void:
	var ability := _ability(A.Shape.CONE)
	ability.area_size = 6.0
	ability.cone_angle = 60.0
	ability.wind_up = 0.6
	assert_eq(
		AbilityInfo.describe(ability, 0.95),
		(
			"Flame Jab\nFire + Slashing · Melee\nCone 6 m, 60°\n"
			+ "Power 30 · Cooldown 8 s · Wind-up 0.6 s"
		)
	)


func test_describe_instant_non_damaging_ability() -> void:
	var ability := _ability(A.Shape.SELF, A.Effect.SHIELD)
	ability.damage_types.assign([])
	ability.power = 0.0
	ability.effect_magnitude = 0.4
	ability.effect_duration = 4.0
	assert_eq(
		AbilityInfo.describe(ability, 0.95),
		(
			"Flame Jab\nNo damage\nSelf\nPower 0 · Cooldown 8 s · Instant\n"
			+ "Shield: -40 % damage taken for 4 s"
		)
	)


func test_describe_shapes() -> void:
	var ability := _ability(A.Shape.SINGLE)
	ability.reach = 2.5
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nSingle target, reach 2.5 m\n")
	ability.shape = A.Shape.PROJECTILE
	ability.reach = 12.0
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nProjectile, reach 12 m\n")
	ability.shape = A.Shape.CIRCLE
	ability.area_size = 3.0
	ability.reach = 0.0
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nCircle 3 m around itself\n")
	ability.reach = 8.0
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nCircle 3 m, reach 8 m\n")
	ability.shape = A.Shape.DASH
	ability.reach = 6.0
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "\nDash 6 m\n")


func test_describe_effects() -> void:
	var cases := [
		[A.Effect.IMMOBILIZE, 0.0, "Immobilize for 2 s"],
		[A.Effect.TAUNT, 0.0, "Taunt for 2 s"],
		[A.Effect.BUFF, 0.25, "Buff: +25 % damage dealt for 2 s"],
		[A.Effect.SLOW, 0.4, "Slow: -40 % move speed for 2 s"],
		[A.Effect.WEAKEN, 0.2, "Weaken: +20 % damage taken for 2 s"],
	]
	for case: Array in cases:
		var ability := _ability(A.Shape.SINGLE, case[0])
		ability.effect_magnitude = case[1]
		ability.effect_duration = 2.0
		assert_true(AbilityInfo.describe(ability, 0.95).ends_with("\n" + case[2]), case[2])


func test_describe_heal_shows_the_decay_per_use() -> void:
	var ability := _ability(A.Shape.SELF, A.Effect.HEAL)
	ability.effect_magnitude = 0.25
	assert_true(
		AbilityInfo.describe(ability, 0.95).ends_with("\nHeal 25 % of max HP (-5 % per use)")
	)


func test_describe_knockback() -> void:
	var ability := _ability(A.Shape.SINGLE, A.Effect.KNOCKBACK)
	ability.effect_magnitude = 4.0
	assert_true(AbilityInfo.describe(ability, 0.95).ends_with("\nKnockback 4 m"))


func test_matchup_labels() -> void:
	var ability := _ability(A.Shape.SINGLE)
	ability.damage_types.assign([D.FIRE])
	var weak := Fx.creature_type(&"weak", [], [], [D.FIRE])
	var tough := Fx.creature_type(&"tough", [], [D.FIRE])
	var immune := Fx.creature_type(&"immune", [], [], [], [D.FIRE])
	var fiery := Fx.creature_type(&"fiery", [D.FIRE])
	assert_eq(AbilityInfo.matchup(ability, [], [weak], _chart), "×1.5 effective")
	assert_eq(AbilityInfo.matchup(ability, [], [tough], _chart), "×0.5 resisted")
	assert_eq(AbilityInfo.matchup(ability, [], [immune], _chart), "immune")
	assert_eq(AbilityInfo.matchup(ability, [], [Fx.creature_type()], _chart), "×1 neutral")
	assert_eq(AbilityInfo.matchup(ability, [fiery], [weak], _chart), "×1.88 effective")


func test_matchup_of_a_non_damaging_ability() -> void:
	var ability := _ability(A.Shape.SELF, A.Effect.SHIELD)
	ability.power = 0.0
	ability.damage_types.assign([])
	assert_eq(AbilityInfo.matchup(ability, [], [Fx.creature_type()], _chart), "no damage")


func test_against_names_the_enemy_slot() -> void:
	var ability := _ability(A.Shape.SINGLE)
	ability.damage_types.assign([D.FIRE])
	var weak := Fx.creature_type(&"weak", [], [], [D.FIRE])
	weak.display_name = "Weak"
	var species := Fx.species([weak])
	assert_eq(
		AbilityInfo.against(ability, [], TeamMember.of(species), _chart),
		"vs Test Beast: ×1.5 effective"
	)
	assert_eq(
		AbilityInfo.against(ability, [], Fx.dummy_member(weak), _chart),
		"vs Training Dummy (Weak): ×1.5 effective"
	)
	assert_eq(
		AbilityInfo.against(ability, [], TeamMember.random_pick(), _chart), "vs Random: unknown"
	)
	assert_eq(AbilityInfo.against(ability, [], null, _chart), "vs empty slot: unknown")


func test_against_a_dummy_without_a_creature_type() -> void:
	var ability := _ability(A.Shape.SINGLE)
	ability.damage_types.assign([D.FIRE])
	var member := Fx.dummy_member(null)
	assert_eq(AbilityInfo.against(ability, [], member, _chart), "vs Training Dummy: ×1 neutral")


func test_describe_heal_decay_of_0_9_is_10_percent() -> void:
	var ability := _ability(A.Shape.SELF, A.Effect.HEAL)
	ability.effect_magnitude = 0.25
	assert_true(AbilityInfo.describe(ability, 0.9).ends_with("(-10 % per use)"))


func test_matchup_shows_the_clamped_multiplier() -> void:
	var config := TypeConfig.new()
	config.clamp_max = 1.6
	var ability := _ability(A.Shape.SINGLE)
	ability.damage_types.assign([D.FIRE])
	var weak := Fx.creature_type(&"weak", [], [], [D.FIRE])
	var fiery := Fx.creature_type(&"fiery", [D.FIRE])
	assert_eq(
		AbilityInfo.matchup(ability, [fiery], [weak], TypeChart.new(config)), "×1.6 effective"
	)


func test_describe_names_the_category() -> void:
	var ability := _ability(A.Shape.SINGLE)
	var cases := [
		[A.Category.MELEE, "Melee"], [A.Category.RANGED, "Ranged"], [A.Category.MENTAL, "Mental"]
	]
	for case: Array in cases:
		ability.category = case[0]
		var expected := "\nFire + Slashing · %s\n" % case[1]
		assert_string_contains(AbilityInfo.describe(ability, 0.95), expected)


func test_describe_scales_the_cooldown_by_the_cooldown_factor() -> void:
	var ability := Fx.ability(&"strike", [D.SLASHING], 10.0, 7.0)
	assert_string_contains(AbilityInfo.describe(ability, 0.95), "Cooldown 7 s")
	assert_string_contains(AbilityInfo.describe(ability, 0.95, 1.2), "Cooldown 8.4 s")
