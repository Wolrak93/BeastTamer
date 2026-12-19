extends GutTest
## Tests for TrainerBrain scores of the Cycle 2 effects (spec §6): heal, slow, weaken, knockback.

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const Shape = AbilityData.Shape
const Effect = AbilityData.Effect
const Kind = TrainerOrder.Kind
const DECAY := 0.95


## Always uses a special, always the best one; no dodges, stances or focus fire.
func _profile() -> TrainerProfile:
	var profile := TrainerProfile.new()
	profile.decision_quality = 1.0
	profile.special_chance = 1.0
	profile.dodge_chance = 0.0
	profile.focus_fire = false
	profile.manage_stances = false
	return profile


func _brain() -> TrainerBrain:
	var calculator := DamageCalculator.new(TypeChart.new(TypeConfig.new()))
	return TrainerBrain.new(_profile(), calculator, {}, DECAY, 7)


## A special with [param effect]; damaging (fire, power 10) unless [param power] is 0.
func _special(
	effect: Effect,
	magnitude: float,
	shape: Shape = Shape.SINGLE,
	reach: float = 8.0,
	power: float = 10.0,
) -> AbilityData:
	var a := Fx.ability(&"special", [D.FIRE] if power > 0.0 else [], power, 5.0)
	a.shape = shape
	a.reach = reach
	a.effect = effect
	a.effect_magnitude = magnitude
	if effect in [Effect.SLOW, Effect.WEAKEN]:
		a.effect_duration = 4.0
	return a


func _heal(shape: Shape = Shape.SELF, magnitude: float = 0.25) -> AbilityData:
	var a := _special(Effect.HEAL, magnitude, shape, 0.0, 0.0)
	a.area_size = 4.0
	return a


func _me(specials: Array) -> BeastState:
	var me := Fx.beast(null, 1)
	me.species.specials.assign(specials)
	return me


func _enemy() -> BeastState:
	return Fx.beast(Fx.species(), 0)


func _decide(p: Perception) -> Array[TrainerOrder]:
	var team: Array[Perception] = [p]
	var orders := _brain().decide(team, [] as Array[BeastState])
	return orders.filter(func(o: TrainerOrder) -> bool: return o.kind == Kind.ABILITY)


func _far_enemy() -> Array:
	return [[_enemy(), Vector3(0, 0, -20)]]


# --- heal ---------------------------------------------------------------------


func test_heal_waits_until_enough_hp_is_missing() -> void:
	var me := _me([_heal()])
	me.hp = 80.0
	assert_eq(_decide(Fx.perception(me, Vector3.ZERO, [], _far_enemy())).size(), 0)
	me.hp = 60.0
	var orders := _decide(Fx.perception(me, Vector3.ZERO, [], _far_enemy()))
	assert_eq(orders.size(), 1)
	assert_null(orders[0].target)


func test_area_heal_counts_hurt_allies_inside() -> void:
	var me := _me([_heal(Shape.CIRCLE)])
	var ally := Fx.beast(null, 1)
	ally.hp = 40.0
	var outside := Fx.perception(me, Vector3.ZERO, [[ally, Vector3(10, 0, 0)]], _far_enemy())
	assert_eq(_decide(outside).size(), 0, "the hurt ally is out of the area")
	var inside := Fx.perception(me, Vector3.ZERO, [[ally, Vector3(2, 0, 0)]], _far_enemy())
	assert_eq(_decide(inside).size(), 1)


func test_area_heal_ignores_dead_allies() -> void:
	var me := _me([_heal(Shape.CIRCLE)])
	var ally := Fx.beast(null, 1)
	ally.apply_damage(100)
	var p := Fx.perception(me, Vector3.ZERO, [[ally, Vector3(2, 0, 0)]], _far_enemy())
	assert_eq(_decide(p).size(), 0, "a dead ally cannot be healed")


func test_heal_beats_an_attack_when_badly_hurt() -> void:
	var me := _me([_special(Effect.NONE, 0.0), _heal(Shape.SELF, 0.5)])
	me.hp = 60.0
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -1.5)]])
	assert_eq(_decide(p)[0].slot, 1, "40 HP restored beats 10 damage")


func test_faded_heal_loses_to_an_attack() -> void:
	var me := _me([_special(Effect.NONE, 0.0), _heal(Shape.SELF, 0.5)])
	me.hp = 60.0
	me.heals_cast = 60  # 0.5 x 0.95^60 = 2 % of max HP left
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -1.5)]])
	assert_eq(_decide(p)[0].slot, 0)


## Two identical enemies at the same distance; returns the one the brain targets.
func _pick(me: BeastState, first: BeastState, second: BeastState) -> BeastState:
	var enemies := [[first, Vector3(-3, 0, -3)], [second, Vector3(3, 0, -3)]]
	var orders := _decide(Fx.perception(me, Vector3.ZERO, [], enemies))
	return orders[0].target if not orders.is_empty() else null


# --- slow ---------------------------------------------------------------------


func test_slow_prefers_a_ranged_target() -> void:
	var me := _me([_special(Effect.SLOW, 0.4)])
	var ranged := _enemy()
	ranged.species.basic_attack.reach = 7.0
	assert_eq(_pick(me, _enemy(), ranged), ranged)


func test_slow_prefers_a_target_that_keeps_away() -> void:
	var me := _me([_special(Effect.SLOW, 0.4)])
	var kiting := _enemy()
	kiting.set_stance(Fx.stance(&"keep_distance"))
	assert_eq(_pick(me, _enemy(), kiting), kiting)


func test_pure_slow_and_weaken_are_not_reapplied() -> void:
	for effect: Effect in [Effect.SLOW, Effect.WEAKEN]:
		var me := _me([_special(effect, 0.3, Shape.SINGLE, 8.0, 0.0)])
		var enemy := _enemy()
		var p := Fx.perception(me, Vector3.ZERO, [], [[enemy, Vector3(0, 0, -3)]])
		assert_eq(_decide(p).size(), 1, "fresh target: %d" % effect)
		enemy.add_status(effect, 4.0, 0.3)
		assert_eq(_decide(p).size(), 0, "already affected: %d" % effect)


# --- weaken -------------------------------------------------------------------


func test_weaken_prefers_the_focus_target() -> void:
	var me := _me([_special(Effect.WEAKEN, 0.25)])
	var focus := _enemy()
	me.current_target = focus
	assert_eq(_pick(me, _enemy(), focus), focus)


# --- knockback ----------------------------------------------------------------


func test_knockback_goes_for_an_enemy_winding_up() -> void:
	var me := _me([_special(Effect.KNOCKBACK, 3.0)])
	var idle := _enemy()
	var casting := _enemy()
	var p := Fx.perception(
		me, Vector3.ZERO, [], [[idle, Vector3(-3, 0, -3)], [casting, Vector3(3, 0, -3)]]
	)
	p.enemies[1].wind_up_left = 2.0
	assert_eq(_decide(p)[0].target, casting)


func test_area_knockback_counts_every_enemy_inside() -> void:
	# A plain shot (60 damage) beats the circle on one winding-up enemy (10 + 30) but not on
	# two of them (2 x (10 + 30)).
	var quake := _special(Effect.KNOCKBACK, 3.0, Shape.CIRCLE, 0.0)
	quake.area_size = 3.0
	var me := _me([_special(Effect.NONE, 0.0, Shape.SINGLE, 8.0, 60.0), quake])
	var both_inside := Fx.perception(
		me, Vector3.ZERO, [], [[_enemy(), Vector3(2, 0, 0)], [_enemy(), Vector3(0, 0, -2)]]
	)
	var one_inside := Fx.perception(
		me, Vector3.ZERO, [], [[_enemy(), Vector3(2, 0, 0)], [_enemy(), Vector3(0, 0, -6)]]
	)
	for p: Perception in [both_inside, one_inside]:
		for enemy in p.enemies:
			enemy.wind_up_left = 2.0
	assert_eq(_decide(both_inside)[0].slot, 1, "two interrupted wind-ups")
	assert_eq(_decide(one_inside)[0].slot, 0, "only one enemy in the area")


func test_knockback_skips_a_wind_up_it_cannot_reach_in_time() -> void:
	# Reaction delay 0.4 s (profile default) + own wind-up 0.3 s = 0.7 s until it lands.
	var push := _special(Effect.KNOCKBACK, 3.0, Shape.SINGLE, 8.0, 0.0)
	push.wind_up = 0.3
	var enemy := [[_enemy(), Vector3(0, 0, -3)]]
	var late := Fx.perception(_me([push]), Vector3.ZERO, [], enemy)
	late.enemies[0].wind_up_left = 0.5
	assert_eq(_decide(late).size(), 0, "the wind-up resolves before the push lands")
	var early := Fx.perception(_me([push]), Vector3.ZERO, [], enemy)
	early.enemies[0].wind_up_left = 0.9
	assert_eq(_decide(early).size(), 1, "the push lands while the enemy still winds up")


func test_ranged_beast_pushes_a_melee_attacker_away() -> void:
	var knockback := _special(Effect.KNOCKBACK, 3.0, Shape.SINGLE, 2.5, 0.0)
	var enemy := [[_enemy(), Vector3(0, 0, -1.5)]]
	var melee_me := _me([knockback])
	assert_eq(_decide(Fx.perception(melee_me, Vector3.ZERO, [], enemy)).size(), 0)
	var ranged_me := _me([knockback])
	ranged_me.species.basic_attack.reach = 7.0
	assert_eq(_decide(Fx.perception(ranged_me, Vector3.ZERO, [], enemy)).size(), 1)
