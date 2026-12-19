extends GutTest
## Tests for BeastState (runtime HP, status effects, damage modifiers).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Effect = AbilityData.Effect


func test_starts_alive_at_full_hp() -> void:
	var b := Fx.beast(Fx.species(), 0, Fx.stats(80))
	assert_eq(b.hp, 80.0)
	assert_eq(b.max_hp, 80.0)
	assert_true(b.is_alive())


func test_keeps_species_and_team() -> void:
	var s := Fx.species()
	var b := BeastState.new(s, 1, Fx.stats())
	assert_eq(b.species, s)
	assert_eq(b.team, 1)


func test_keeps_its_stats() -> void:
	var stats := Fx.stats(80, 20, 30)
	var b := BeastState.new(Fx.species(), 0, stats)
	assert_eq(b.stats, stats)


func test_max_hp_comes_from_the_hp_stat() -> void:
	var stats := StatBlock.compute(Fx.species(), 128, StatConfig.new())
	var b := BeastState.new(Fx.species(), 0, stats)
	assert_eq(b.max_hp, 245.0)


func test_apply_damage_reduces_hp_and_returns_applied() -> void:
	var b := Fx.beast()
	assert_eq(b.apply_damage(30), 30)
	assert_eq(b.hp, 70.0)


func test_lethal_damage_kills_and_floors_at_zero() -> void:
	var b := Fx.beast()
	assert_eq(b.apply_damage(250), 100, "only the remaining HP counts as applied")
	assert_eq(b.hp, 0.0)
	assert_false(b.is_alive())


func test_dead_beast_takes_no_damage() -> void:
	var b := Fx.beast()
	b.apply_damage(100)
	assert_eq(b.apply_damage(10), 0)


func test_negative_damage_is_ignored() -> void:
	var b := Fx.beast()
	assert_eq(b.apply_damage(-10), 0)
	assert_eq(b.hp, 100.0)


func test_status_effect_lifecycle() -> void:
	var b := Fx.beast()
	assert_false(b.has_status(Effect.IMMOBILIZE))
	b.add_status(Effect.IMMOBILIZE, 2.0)
	assert_true(b.has_status(Effect.IMMOBILIZE))
	assert_true(b.is_immobilized())
	b.tick(1.0)
	assert_true(b.has_status(Effect.IMMOBILIZE))
	b.tick(1.0)
	assert_false(b.has_status(Effect.IMMOBILIZE))
	assert_false(b.is_immobilized())


func test_reapplying_status_keeps_longer_duration() -> void:
	var b := Fx.beast()
	b.add_status(Effect.IMMOBILIZE, 3.0)
	b.add_status(Effect.IMMOBILIZE, 1.0)
	b.tick(2.0)
	assert_true(b.has_status(Effect.IMMOBILIZE), "the shorter re-application must not shorten it")


func test_taunt_remembers_its_source() -> void:
	var b := Fx.beast()
	var taunter := Fx.beast(null, 1)
	b.add_status(Effect.TAUNT, 2.0, 0.0, taunter)
	assert_eq(b.get_taunt_source(), taunter)
	b.tick(2.0)
	assert_null(b.get_taunt_source())


func test_default_damage_multipliers_are_neutral() -> void:
	var b := Fx.beast()
	assert_eq(b.get_damage_dealt_multiplier(), 1.0)
	assert_eq(b.get_damage_taken_multiplier(), 1.0)


func test_shield_reduces_damage_taken() -> void:
	var b := Fx.beast()
	b.add_status(Effect.SHIELD, 3.0, 0.4)
	assert_almost_eq(b.get_damage_taken_multiplier(), 0.6, 0.0001)


func test_buff_increases_damage_dealt() -> void:
	var b := Fx.beast()
	b.add_status(Effect.BUFF, 3.0, 0.25)
	assert_almost_eq(b.get_damage_dealt_multiplier(), 1.25, 0.0001)


func test_external_modifiers_combine_with_status() -> void:
	# External modifiers are set by stances later (e.g. Reckless: dealt 1.2, taken 1.15).
	var b := Fx.beast()
	b.set_external_modifiers(1.2, 1.15)
	b.add_status(Effect.SHIELD, 3.0, 0.5)
	assert_almost_eq(b.get_damage_dealt_multiplier(), 1.2, 0.0001)
	assert_almost_eq(b.get_damage_taken_multiplier(), 0.575, 0.0001)


func test_damage_taken_multiplier_never_negative() -> void:
	var b := Fx.beast()
	b.add_status(Effect.SHIELD, 3.0, 1.5)
	assert_eq(b.get_damage_taken_multiplier(), 0.0)


func test_tick_also_advances_cooldowns() -> void:
	var b := Fx.beast()
	b.cooldowns.start(&"strike", 1.0)
	b.tick(1.0)
	assert_true(b.cooldowns.is_ready(&"strike"))


func test_invulnerability_lasts_for_its_duration() -> void:
	var beast := Fx.beast()
	assert_false(beast.is_invulnerable())
	beast.make_invulnerable(0.3)
	assert_true(beast.is_invulnerable())
	beast.tick(0.2)
	assert_true(beast.is_invulnerable())
	beast.tick(0.2)
	assert_false(beast.is_invulnerable())


func test_invulnerability_keeps_longer_window() -> void:
	var beast := Fx.beast()
	beast.make_invulnerable(0.5)
	beast.make_invulnerable(0.1)
	beast.tick(0.3)
	assert_true(beast.is_invulnerable())
