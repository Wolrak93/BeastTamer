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


func test_dead_beast_is_not_healed() -> void:
	var b := Fx.beast()
	b.apply_damage(100)
	assert_eq(b.heal(20), 0)
	assert_false(b.is_alive())
