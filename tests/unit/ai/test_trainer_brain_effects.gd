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
	return TrainerBrain.new(_profile(), calculator, {}, 7, DECAY)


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
