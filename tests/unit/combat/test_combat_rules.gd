extends GutTest
## Tests for CombatRules (basic attacks honour reach, cooldown and stance attack rate).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _calc: DamageCalculator


func before_each() -> void:
	_calc = DamageCalculator.new(TypeChart.new(TypeConfig.new()))


func test_can_attack_in_reach_when_ready() -> void:
	assert_true(CombatRules.can_basic_attack(Fx.beast_with_reach(2.0), Fx.beast(null, 1), 1.5))


func test_cannot_attack_out_of_reach() -> void:
	assert_false(CombatRules.can_basic_attack(Fx.beast_with_reach(2.0), Fx.beast(null, 1), 2.5))


func test_cannot_attack_on_cooldown() -> void:
	var attacker := Fx.beast_with_reach(2.0)
	attacker.cooldowns.start(attacker.species.basic_attack.id, 1.0)
	assert_false(CombatRules.can_basic_attack(attacker, Fx.beast(null, 1), 1.0))


func test_cannot_attack_dead_target_or_while_dead() -> void:
	var target := Fx.beast(null, 1)
	target.apply_damage(9999)
	assert_false(CombatRules.can_basic_attack(Fx.beast(), target, 1.0))
	var dead := Fx.beast()
	dead.apply_damage(9999)
	assert_false(CombatRules.can_basic_attack(dead, Fx.beast(null, 1), 1.0))


func test_perform_basic_attack_damages_and_starts_cooldown() -> void:
	var attacker := Fx.beast()
	var target := Fx.beast(null, 1)
	var result := CombatRules.perform_basic_attack(attacker, target, _calc)
	assert_eq(result.amount, 5)  # power 5, equal stats
	assert_eq(target.hp, 95.0)
	assert_false(attacker.cooldowns.is_ready(attacker.species.basic_attack.id))


func test_attack_rate_shortens_or_lengthens_cooldown() -> void:
	var reckless := Fx.beast()
	reckless.set_stance(Fx.stance(&"reckless"))
	assert_almost_eq(CombatRules.basic_attack_cooldown(reckless), 1.0 / 1.3, 0.0001)
	var evasive := Fx.beast()
	evasive.set_stance(Fx.stance(&"evasive"))
	assert_almost_eq(CombatRules.basic_attack_cooldown(evasive), 1.0 / 0.6, 0.0001)


func test_basic_attack_cooldown_scales_with_the_cooldown_factor() -> void:
	var fast := Fx.beast(Fx.species(), 0, Fx.stats_with_cooldown_factor(0.8))
	assert_almost_eq(CombatRules.basic_attack_cooldown(fast), 0.8, 0.0001)
	fast.set_stance(Fx.stance(&"reckless"))
	assert_almost_eq(CombatRules.basic_attack_cooldown(fast), 0.8 / 1.3, 0.0001)
