extends GutTest
## Tests for TrainerBrain: "Dodge now!", stances and focus fire of an AI trainer.

const Fx = preload("res://tests/helpers/fixtures.gd")
const D = DamageType.Type
const Kind = TrainerOrder.Kind
const STANCE_IDS := [
	&"balanced", &"evasive", &"keep_distance", &"protect_partner", &"reckless", &"seek_melee"
]


## Only the tactic under test is switched on by each test.
func _profile() -> TrainerProfile:
	var profile := TrainerProfile.new()
	profile.special_chance = 0.0
	profile.dodge_chance = 0.0
	profile.focus_fire = false
	profile.manage_stances = false
	return profile


func _brain(profile: TrainerProfile, rng_seed: int = 7) -> TrainerBrain:
	var stances := {}
	for id: StringName in STANCE_IDS:
		stances[id] = Fx.stance(id)
	var calculator := DamageCalculator.new(TypeChart.new(TypeConfig.new()))
	return TrainerBrain.new(profile, calculator, stances, CombatConfig.new().heal_decay, rng_seed)


func _of_kind(orders: Array[TrainerOrder], kind: Kind) -> Array[TrainerOrder]:
	return orders.filter(func(o: TrainerOrder) -> bool: return o.kind == kind)


func _decide(brain: TrainerBrain, p: Perception, kind: Kind) -> Array[TrainerOrder]:
	var team: Array[Perception] = [p]
	return _of_kind(brain.decide(team, []), kind)


func _enemy(creature_types: Array = []) -> BeastState:
	return Fx.beast(Fx.species(creature_types), 0)


func _threatened(me: BeastState, source_team: int = 0, id: int = 1) -> Perception:
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -3)]])
	p.threats.append(
		Perception.ThreatView.new(id, Vector3(0, 0, -1), 2.5, 0.6, source_team, Fx.NEUTRAL_STAT)
	)
	return p


func _dodging_profile() -> TrainerProfile:
	var profile := _profile()
	profile.dodge_chance = 1.0
	return profile


# --- dodge now ----------------------------------------------------------------


func test_dodges_when_standing_in_an_enemy_telegraph() -> void:
	var me := Fx.beast(null, 1)
	var orders := _decide(_brain(_dodging_profile()), _threatened(me), Kind.DODGE)
	assert_eq(orders.size(), 1)
	assert_eq(orders[0].beast, me)


func test_ignores_own_teams_telegraph() -> void:
	var me := Fx.beast(null, 1)
	assert_eq(_decide(_brain(_dodging_profile()), _threatened(me, 1), Kind.DODGE).size(), 0)


func test_no_dodge_while_dodge_now_cools_down() -> void:
	var me := Fx.beast(null, 1)
	me.cooldowns.start(BeastBrain.DODGE_NOW_COOLDOWN_KEY, 5.0)
	assert_eq(_decide(_brain(_dodging_profile()), _threatened(me), Kind.DODGE).size(), 0)


func test_dodge_chance_zero_never_dodges() -> void:
	var me := Fx.beast(null, 1)
	assert_eq(_decide(_brain(_profile()), _threatened(me), Kind.DODGE).size(), 0)


func test_dodge_roll_is_made_once_per_telegraph() -> void:
	var profile := _profile()
	profile.dodge_chance = 0.5
	for rng_seed in 6:
		var brain := _brain(profile, rng_seed)
		var me := Fx.beast(null, 1)
		var outcomes := {}
		for i in 10:
			outcomes[_decide(brain, _threatened(me), Kind.DODGE).size()] = true
		assert_eq(outcomes.size(), 1, "seed %d" % rng_seed)


func test_dodging_beast_uses_no_special_in_the_same_decision() -> void:
	var profile := _dodging_profile()
	profile.special_chance = 1.0
	var me := Fx.beast(null, 1)
	var bite := Fx.ability(&"bite", [D.SLASHING], 10.0, 5.0)
	bite.reach = 5.0
	me.species.specials.append(bite)
	var team: Array[Perception] = [_threatened(me)]
	var orders := _brain(profile).decide(team, [])
	assert_eq(_of_kind(orders, Kind.DODGE).size(), 1)
	assert_eq(_of_kind(orders, Kind.ABILITY).size(), 0)


# --- stances ------------------------------------------------------------------


func _stance_profile() -> TrainerProfile:
	var profile := _profile()
	profile.manage_stances = true
	return profile


func _stance_order(me: BeastState) -> Array[TrainerOrder]:
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -8)]])
	return _decide(_brain(_stance_profile()), p, Kind.STANCE)


func test_melee_beast_gets_the_melee_stance() -> void:
	var me := Fx.beast_with_reach(2.0, 1)
	me.set_stance(Fx.stance(&"evasive"))
	assert_eq(_stance_order(me)[0].stance.id, &"balanced")


func test_ranged_beast_gets_the_ranged_stance() -> void:
	var orders := _stance_order(Fx.beast_with_reach(7.0, 1))
	assert_eq(orders[0].stance.id, &"keep_distance")


func test_badly_hurt_beast_gets_the_low_hp_stance() -> void:
	var me := Fx.beast_with_reach(2.0, 1)
	me.apply_damage(75)
	assert_eq(_stance_order(me)[0].stance.id, &"evasive")


func test_no_stance_order_when_already_in_the_wanted_stance() -> void:
	assert_eq(_stance_order(Fx.beast_with_reach(2.0, 1)).size(), 0)


func test_no_stance_orders_without_stance_management() -> void:
	var me := Fx.beast_with_reach(7.0, 1)
	var p := Fx.perception(me, Vector3.ZERO, [], [[_enemy(), Vector3(0, 0, -8)]])
	assert_eq(_decide(_brain(_profile()), p, Kind.STANCE).size(), 0)


# --- focus fire ---------------------------------------------------------------


func _focus_profile() -> TrainerProfile:
	var profile := _profile()
	profile.focus_fire = true
	return profile


func _focus(me: BeastState, enemies: Array) -> Array[TrainerOrder]:
	var p := Fx.perception(me, Vector3.ZERO, [], enemies)
	return _decide(_brain(_focus_profile()), p, Kind.FOCUS_TARGET)


func test_focuses_the_enemy_with_the_better_type_matchup() -> void:
	var soft := _enemy([Fx.creature_type(&"soft", [], [], [D.BLUDGEONING])])
	var orders := _focus(
		Fx.beast(null, 1), [[_enemy(), Vector3(0, 0, -2)], [soft, Vector3(0, 0, 6)]]
	)
	assert_eq(orders.size(), 1)
	assert_eq(orders[0].target, soft)


func test_focuses_the_wounded_enemy_when_matchups_are_equal() -> void:
	var wounded := _enemy()
	wounded.apply_damage(70)
	var orders := _focus(
		Fx.beast(null, 1), [[_enemy(), Vector3(0, 0, -2)], [wounded, Vector3(0, 0, 6)]]
	)
	assert_eq(orders[0].target, wounded)


func test_no_new_focus_order_for_the_current_focus() -> void:
	var me := Fx.beast(null, 1)
	var wounded := _enemy()
	wounded.apply_damage(70)
	me.target_priority.set_ordered([wounded])
	var orders := _focus(me, [[_enemy(), Vector3(0, 0, -2)], [wounded, Vector3(0, 0, 6)]])
	assert_eq(orders.size(), 0)


func test_keeps_the_current_focus_unless_another_is_clearly_better() -> void:
	var me := Fx.beast(null, 1)
	var current := _enemy()
	var slightly_hurt := _enemy()
	slightly_hurt.apply_damage(10)
	me.target_priority.set_ordered([current])
	var orders := _focus(me, [[current, Vector3(0, 0, -2)], [slightly_hurt, Vector3(0, 0, 6)]])
	assert_eq(orders.size(), 0)


func test_no_focus_orders_without_focus_fire() -> void:
	var soft := _enemy([Fx.creature_type(&"soft", [], [], [D.BLUDGEONING])])
	var me := Fx.beast(null, 1)
	var p := Fx.perception(me, Vector3.ZERO, [], [[soft, Vector3(0, 0, 6)]])
	assert_eq(_decide(_brain(_profile()), p, Kind.FOCUS_TARGET).size(), 0)


func test_dead_beast_gets_no_orders() -> void:
	var profile := _dodging_profile()
	profile.focus_fire = true
	profile.manage_stances = true
	var me := Fx.beast_with_reach(7.0, 1)
	var p := _threatened(me)
	me.apply_damage(9999)
	var team: Array[Perception] = [p]
	assert_eq(_brain(profile).decide(team, []).size(), 0)
