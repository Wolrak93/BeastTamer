extends GutTest
## Tests for the Cycle 2 effects in core (spec §5): slow, weaken, heal with decay, knockback.

const Fx = preload("res://tests/helpers/fixtures.gd")
const Effect = AbilityData.Effect
const DECAY := 0.95


func test_slow_reduces_move_speed_for_its_duration() -> void:
	var b := Fx.beast()
	assert_eq(b.get_move_speed_multiplier(), 1.0)
	b.add_status(Effect.SLOW, 3.0, 0.4)
	assert_almost_eq(b.get_move_speed_multiplier(), 0.6, 0.0001)
	b.tick(3.1)
	assert_eq(b.get_move_speed_multiplier(), 1.0)


func test_weaken_increases_damage_taken() -> void:
	var b := Fx.beast()
	b.add_status(Effect.WEAKEN, 5.0, 0.25)
	assert_almost_eq(b.get_damage_taken_multiplier(), 1.25, 0.0001)


func test_weaken_multiplies_with_stance_and_shield() -> void:
	var b := Fx.beast()
	b.set_external_modifiers(1.0, 1.2)
	b.add_status(Effect.SHIELD, 5.0, 0.5)
	b.add_status(Effect.WEAKEN, 5.0, 0.25)
	assert_almost_eq(b.get_damage_taken_multiplier(), 1.2 * 0.5 * 1.25, 0.0001)


func test_heal_restores_hp_up_to_max() -> void:
	var b := Fx.beast()
	b.apply_damage(30)
	assert_eq(b.heal(20), 20)
	assert_eq(b.heal(50), 10, "capped at max HP")
	assert_eq(b.hp, 100.0)


func test_heal_never_exceeds_max_hp_with_fractional_hp() -> void:
	var b := Fx.beast()
	b.hp = 99.4
	assert_eq(b.heal(5), 1)
	assert_eq(b.hp, 100.0)


func test_dead_beast_is_not_healed() -> void:
	var b := Fx.beast()
	b.apply_damage(100)
	assert_eq(b.heal(20), 0)
	assert_false(b.is_alive())


func _heal(magnitude: float = 0.25) -> AbilityData:
	var a := Fx.ability(&"mend", [], 0.0, 10.0)
	a.shape = AbilityData.Shape.SELF
	a.effect = Effect.HEAL
	a.effect_magnitude = magnitude
	return a


func _states(beasts: Array) -> Array[BeastState]:
	var states: Array[BeastState] = []
	states.assign(beasts)
	return states


func test_heal_amount_is_a_share_of_the_targets_max_hp() -> void:
	var caster := Fx.beast()
	var target := Fx.beast(Fx.species([], 10.0, 10.0, 200.0))
	assert_eq(AbilityRules.heal_amount(_heal(0.25), caster, target, DECAY), 50)


func test_each_heal_of_a_caster_is_weaker() -> void:
	var caster := Fx.beast()
	var ability := _heal(0.25)
	var amounts := []
	for i in 3:
		caster.hp = 1.0
		amounts.append(AbilityRules.resolve_heal(ability, caster, _states([caster]), DECAY)[0])
	assert_eq(amounts, [25, 24, 23], "25, 23.75 and 22.56 rounded")
	assert_eq(caster.heals_cast, 3)


func test_one_area_heal_counts_as_one_use() -> void:
	var caster := Fx.beast()
	var ally := Fx.beast()
	caster.hp = 50.0
	ally.hp = 50.0
	var restored := AbilityRules.resolve_heal(_heal(0.2), caster, _states([caster, ally]), DECAY)
	assert_eq(restored[0], 20)
	assert_eq(restored[1], 20)
	assert_eq(caster.heals_cast, 1)
	assert_eq(ally.heals_cast, 0)


func test_total_healing_of_a_caster_is_bounded() -> void:
	var caster := Fx.beast()
	var ability := _heal(0.25)
	var total := 0
	for i in 300:
		caster.hp = 1.0
		total += AbilityRules.resolve_heal(ability, caster, _states([caster]), DECAY)[0]
	# Geometric bound: 0.25 / (1 - 0.95) = 5 x max HP (500), plus rounding.
	assert_lt(total, 550)
	caster.hp = 1.0
	var last := AbilityRules.resolve_heal(ability, caster, _states([caster]), DECAY)[0]
	assert_eq(last, 0, "the heal has faded out")


func test_knockback_pushes_straight_away_from_the_caster() -> void:
	var point := AbilityRules.knockback_point(Vector3.ZERO, Vector3(2, 0, 0), 3.0, 15.0)
	assert_almost_eq(point, Vector3(5, 0, 0), Vector3.ONE * 0.001)


func test_knockback_stays_inside_the_arena() -> void:
	var point := AbilityRules.knockback_point(Vector3(10, 0, 0), Vector3(13, 0, 0), 3.0, 15.0)
	assert_almost_eq(point.x, 15.0 - AbilityRules.ARENA_MARGIN, 0.001)
	var south := AbilityRules.knockback_point(Vector3(0, 0, -10), Vector3(0, 0, -13), 3.0, 15.0)
	assert_almost_eq(south.z, -(15.0 - AbilityRules.ARENA_MARGIN), 0.001)


func test_knockback_on_the_same_spot_still_pushes() -> void:
	var point := AbilityRules.knockback_point(Vector3(1, 0, 1), Vector3(1, 0, 1), 3.0, 15.0)
	assert_almost_eq(point.distance_to(Vector3(1, 0, 1)), 3.0, 0.001)


func test_knockback_is_horizontal_when_the_caster_stands_at_another_height() -> void:
	var point := AbilityRules.knockback_point(Vector3(0, 2, 0), Vector3(2, 0, 0), 3.0, 15.0)
	assert_almost_eq(point, Vector3(5, 0, 0), Vector3.ONE * 0.001)


func test_knockback_on_the_same_spot_pushes_towards_the_arena_centre() -> void:
	var spot := Vector3(14, 0, 0)
	var point := AbilityRules.knockback_point(spot, spot, 3.0, 15.0)
	assert_almost_eq(point, Vector3(11, 0, 0), Vector3.ONE * 0.001)


func test_heal_of_zero_or_less_changes_nothing() -> void:
	var b := Fx.beast()
	b.apply_damage(30)
	assert_eq(b.heal(0), 0)
	assert_eq(b.heal(-5), 0)
	assert_eq(b.hp, 70.0)


func test_healing_a_full_hp_beast_restores_nothing() -> void:
	var b := Fx.beast()
	assert_eq(b.heal(20), 0)
	assert_eq(b.hp, 100.0)
