extends GutTest
## Tests for DamageCalculator (design spec §2.4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const Effect = AbilityData.Effect

var _calc: DamageCalculator


func before_each() -> void:
	_calc = DamageCalculator.new(TypeChart.new(TypeConfig.new()))


func _beast(types: Array = [], strength: int = 10, toughness: int = 10) -> BeastState:
	return Fx.beast(Fx.species(types), 0, Fx.stats(100, strength, toughness))


func test_neutral_damage_equals_power() -> void:
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast(), _beast())
	assert_eq(result.amount, 10)
	assert_eq(result.type_multiplier, 1.0)


func test_strength_toughness_ratio_scales_damage() -> void:
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast([], 20), _beast())
	assert_eq(result.amount, 20)


func test_type_multiplier_applies() -> void:
	var defender := _beast([Fx.creature_type(&"v", [], [], [D.FIRE])])
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast(), defender)
	assert_eq(result.amount, 15)
	assert_eq(result.type_multiplier, 1.5)


func test_affinity_of_attacker_applies() -> void:
	var attacker := _beast([Fx.creature_type(&"aff", [D.FIRE])])
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 8.0), attacker, _beast())
	assert_eq(result.amount, 10)


func test_immunity_deals_zero() -> void:
	var defender := _beast([Fx.creature_type(&"imm", [], [], [], [D.POISON])])
	var result := _calc.calculate(Fx.ability(&"a", [D.POISON], 50.0), _beast(), defender)
	assert_eq(result.amount, 0)
	assert_eq(result.type_multiplier, 0.0)


func test_minimum_damage_is_one() -> void:
	var defender := _beast([Fx.creature_type(&"r", [], [D.FIRE])], 10, 100)
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 1.0), _beast([], 1), defender)
	assert_eq(result.amount, 1)


func test_damage_is_rounded_to_nearest() -> void:
	# 10 * 10 / 30 = 3.33 -> 3 ; 10 * 10 / 6 = 16.67 -> 17
	var weak := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast(), _beast([], 10, 30))
	var strong := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast(), _beast([], 10, 6))
	assert_eq(weak.amount, 3)
	assert_eq(strong.amount, 17)


func test_level_factor_of_the_attacker_scales_damage() -> void:
	var attacker := Fx.beast(Fx.species(), 0, Fx.stats(100, 10, 10, 2.0))
	var defender := Fx.beast(Fx.species(), 1, Fx.stats(100, 10, 10, 5.0))
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), attacker, defender)
	assert_eq(result.amount, 20, "only the attacker's level factor counts")


func test_other_stats_do_not_change_melee_damage() -> void:
	var values: Array[int] = []
	values.resize(Stat.Type.size())
	values.fill(200)
	values[Stat.Type.STRENGTH] = 10
	values[Stat.Type.TOUGHNESS] = 10
	var attacker := Fx.beast(Fx.species(), 0, StatBlock.new(128, values, 1.0, 4.0, 1.0, 10))
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), attacker, _beast())
	assert_eq(result.amount, 10)


func test_attacker_and_defender_modifiers_apply() -> void:
	var attacker := _beast()
	attacker.add_status(Effect.BUFF, 5.0, 0.5)
	var defender := _beast()
	defender.add_status(Effect.SHIELD, 5.0, 0.5)
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 20.0), attacker, defender)
	assert_eq(result.amount, 15)  # 20 * 1.5 * 0.5


func test_non_damaging_ability_deals_zero() -> void:
	var result := _calc.calculate(Fx.ability(&"taunt", [], 0.0), _beast(), _beast())
	assert_eq(result.amount, 0)


func test_full_shield_deals_zero() -> void:
	var defender := _beast()
	defender.add_status(Effect.SHIELD, 5.0, 1.0)
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 20.0), _beast(), defender)
	assert_eq(result.amount, 0)


func test_invulnerable_defender_evades() -> void:
	var defender := _beast()
	defender.make_invulnerable(0.3)
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast(), defender)
	assert_true(result.evaded)
	assert_eq(result.amount, 0)


func test_normal_hit_is_not_evaded() -> void:
	var result := _calc.calculate(Fx.ability(&"a", [D.FIRE], 10.0), _beast(), _beast())
	assert_false(result.evaded)


func test_category_picks_the_stat_pair() -> void:
	var cases := [
		[AbilityData.Category.MELEE, Stat.Type.STRENGTH, Stat.Type.TOUGHNESS],
		[AbilityData.Category.RANGED, Stat.Type.PRECISION, Stat.Type.AGILITY],
		[AbilityData.Category.MENTAL, Stat.Type.WILLPOWER, Stat.Type.RESOLVE],
	]
	for case: Array in cases:
		var ability := Fx.ability(&"a", [D.FIRE], 10.0)
		ability.category = case[0]
		var attacker := Fx.beast(Fx.species(), 0, Fx.stats(100, 10, 10, 1.0, {case[1]: 30}))
		var defender := Fx.beast(Fx.species(), 1, Fx.stats(100, 10, 10, 1.0, {case[2]: 15}))
		assert_eq(_calc.calculate(ability, attacker, defender).amount, 20, str(case[0]))


func test_stats_of_other_categories_do_not_count() -> void:
	var ability := Fx.ability(&"a", [D.FIRE], 10.0)
	ability.category = AbilityData.Category.RANGED
	var others := {Stat.Type.WILLPOWER: 50, Stat.Type.RESOLVE: 50}
	var attacker := Fx.beast(Fx.species(), 0, Fx.stats(100, 50, 10, 1.0, others))
	var defender := Fx.beast(Fx.species(), 1, Fx.stats(100, 10, 50, 1.0, others))
	assert_eq(_calc.calculate(ability, attacker, defender).amount, 10)
