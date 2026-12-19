extends GutTest
## Tests for TrainerBrain: which special an AI trainer orders, and on whom.

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const Shape = AbilityData.Shape
const Effect = AbilityData.Effect
const Kind = TrainerOrder.Kind


## Always uses a special, always the best one; no dodges, stances or focus fire.
func _profile() -> TrainerProfile:
	var profile := TrainerProfile.new()
	profile.decision_quality = 1.0
	profile.special_chance = 1.0
	profile.dodge_chance = 0.0
	profile.focus_fire = false
	profile.manage_stances = false
	return profile


func _brain(profile: TrainerProfile = null, rng_seed: int = 7) -> TrainerBrain:
	var calculator := DamageCalculator.new(TypeChart.new(TypeConfig.new()))
	var heal_decay := CombatConfig.new().heal_decay
	var chosen := profile if profile != null else _profile()
	return TrainerBrain.new(chosen, calculator, {}, heal_decay, rng_seed)


func _special(
	id: StringName,
	types: Array = [D.FIRE],
	shape: Shape = Shape.SINGLE,
	reach: float = 2.0,
	area: float = 0.0,
) -> AbilityData:
	var a := Fx.ability(id, types, 10.0, 5.0)
	a.shape = shape
	a.reach = reach
	a.area_size = area
	return a


func _me(specials: Array) -> BeastState:
	var me := Fx.beast(null, 1)
	me.species.specials.assign(specials)
	return me


func _enemy(creature_types: Array = []) -> BeastState:
	return Fx.beast(Fx.species(creature_types), 0)


func _abilities(orders: Array[TrainerOrder]) -> Array[TrainerOrder]:
	return orders.filter(func(o: TrainerOrder) -> bool: return o.kind == Kind.ABILITY)


func _decide(brain: TrainerBrain, p: Perception, busy: Array = []) -> Array[TrainerOrder]:
	var team: Array[Perception] = [p]
	var busy_states: Array[BeastState] = []
	busy_states.assign(busy)
	return _abilities(brain.decide(team, busy_states))


func test_uses_ready_special_on_enemy_in_reach() -> void:
	var me := _me([_special(&"bite")])
	var enemy := _enemy()
	var orders := _decide(
		_brain(), Fx.perception(me, Vector3.ZERO, [], [[enemy, Vector3(0, 0, -1.5)]])
	)
	assert_eq(orders.size(), 1)
	assert_eq(orders[0].beast, me)
	assert_eq(orders[0].slot, 0)
	assert_eq(orders[0].target, enemy)


func test_skips_special_on_cooldown() -> void:
	var bite := _special(&"bite")
	var me := _me([bite])
	me.cooldowns.start(bite.id, 3.0)
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -1.5)]])
	assert_eq(_decide(_brain(), p).size(), 0)


func test_skips_enemy_far_out_of_reach() -> void:
	var me := _me([_special(&"bite")])
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -10)]])
	assert_eq(_decide(_brain(), p).size(), 0)


func test_accepts_enemy_slightly_out_of_reach() -> void:
	var me := _me([_special(&"bite")])
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -3.5)]])
	assert_eq(_decide(_brain(), p).size(), 1, "the beast walks the last meters")


func test_prefers_special_with_better_type_multiplier() -> void:
	var me := _me([_special(&"flame", [D.FIRE]), _special(&"frost", [D.COLD])])
	var fishy := Fx.creature_type(&"fishy", [], [], [D.COLD])
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy([fishy]), Vector3(0, 0, -1.5)]])
	assert_eq(_decide(_brain(), p)[0].slot, 1)


func test_prefers_enemy_with_better_type_multiplier() -> void:
	var me := _me([_special(&"frost", [D.COLD], Shape.SINGLE, 8.0)])
	var plain := _enemy()
	var fishy := _enemy([Fx.creature_type(&"fishy", [], [], [D.COLD])])
	var enemies := [[plain, Vector3(0, 0, -2)], [fishy, Vector3(0, 0, 5)]]
	var p := Fx.perception(me, Vector3.ZERO, [], enemies)
	assert_eq(_decide(_brain(), p)[0].target, fishy)


func test_ignores_immune_enemy() -> void:
	var me := _me([_special(&"flame", [D.FIRE])])
	var stone := Fx.creature_type(&"stone", [], [], [], [D.FIRE])
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy([stone]), Vector3(0, 0, -1.5)]])
	assert_eq(_decide(_brain(), p).size(), 0)


func test_self_centered_circle_needs_an_enemy_inside() -> void:
	var me := _me([_special(&"slam", [D.BLUDGEONING], Shape.CIRCLE, 0.0, 2.5)])
	var far := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -5)]])
	assert_eq(_decide(_brain(), far).size(), 0)
	var near := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -2)]])
	var orders := _decide(_brain(), near)
	assert_eq(orders.size(), 1)
	assert_null(orders[0].target)


func test_aimed_circle_prefers_enemies_standing_together() -> void:
	var me := _me([_special(&"spores", [D.POISON], Shape.CIRCLE, 8.0, 2.5)])
	var alone := _enemy()
	var pair_a := _enemy()
	var pair_b := _enemy()
	var enemies := [
		[alone, Vector3(0, 0, -4)], [pair_a, Vector3(6, 0, 0)], [pair_b, Vector3(6.5, 0, 0.5)]
	]
	var p := Fx.perception(me, Vector3.ZERO, [], enemies)
	assert_ne(_decide(_brain(), p)[0].target, alone)


func test_taunt_is_used_with_an_enemy_in_its_area() -> void:
	var taunt := _special(&"taunt", [], Shape.CIRCLE, 0.0, 6.0)
	taunt.power = 0.0
	taunt.effect = Effect.TAUNT
	taunt.effect_duration = 4.0
	var p := Fx.perception(_me([taunt]), Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -4)]])
	assert_eq(_decide(_brain(), p).size(), 1)


func test_no_special_while_busy() -> void:
	var me := _me([_special(&"bite")])
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -1.5)]])
	assert_eq(_decide(_brain(), p, [me]).size(), 0)


func test_special_chance_zero_never_uses_specials() -> void:
	var profile := _profile()
	profile.special_chance = 0.0
	var me := _me([_special(&"bite")])
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -1.5)]])
	assert_eq(_decide(_brain(profile), p).size(), 0)


func test_low_decision_quality_sometimes_picks_a_worse_special() -> void:
	var profile := _profile()
	profile.decision_quality = 0.0
	var brain := _brain(profile)
	var me := _me([_special(&"flame", [D.FIRE]), _special(&"frost", [D.COLD])])
	var fishy := Fx.creature_type(&"fishy", [], [], [D.COLD])
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy([fishy]), Vector3(0, 0, -1.5)]])
	var slots := {}
	for i in 40:
		slots[_decide(brain, p)[0].slot] = true
	assert_eq(slots.size(), 2)


# --- self abilities -----------------------------------------------------------


func _self_special(effect: Effect, magnitude: float) -> AbilityData:
	var a := _special(&"self", [], Shape.SELF, 0.0)
	a.power = 0.0
	a.effect = effect
	a.effect_duration = 4.0
	a.effect_magnitude = magnitude
	return a


func test_shield_waits_while_unthreatened_and_healthy() -> void:
	var me := _me([_self_special(Effect.SHIELD, 0.5)])
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -10)]])
	assert_eq(_decide(_brain(), p).size(), 0)


func test_shield_when_an_enemy_attacks_me() -> void:
	var me := _me([_self_special(Effect.SHIELD, 0.5)])
	var enemy := _enemy()
	enemy.current_target = me
	var p := Fx.perception(me, Vector3.ZERO, [], [[enemy, Vector3(0, 0, -1.5)]])
	var orders := _decide(_brain(), p)
	assert_eq(orders.size(), 1)
	assert_null(orders[0].target)


func test_shield_when_badly_hurt() -> void:
	var me := _me([_self_special(Effect.SHIELD, 0.5)])
	me.apply_damage(60)
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -10)]])
	assert_eq(_decide(_brain(), p).size(), 1)


func test_buff_only_when_engaged() -> void:
	var me := _me([_self_special(Effect.BUFF, 0.3)])
	var enemy := _enemy()
	var p := Fx.perception(me, Vector3.ZERO, [], [[enemy, Vector3(0, 0, -1.5)]])
	assert_eq(_decide(_brain(), p).size(), 0, "no target yet")
	me.current_target = enemy
	assert_eq(_decide(_brain(), p).size(), 1)


func test_no_self_effect_while_it_is_still_active() -> void:
	var me := _me([_self_special(Effect.BUFF, 0.3)])
	var enemy := _enemy()
	me.current_target = enemy
	me.add_status(Effect.BUFF, 2.0, 0.3)
	var p := Fx.perception(me, Vector3.ZERO, [], [[enemy, Vector3(0, 0, -1.5)]])
	assert_eq(_decide(_brain(), p).size(), 0)
