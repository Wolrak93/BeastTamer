extends GutTest
## Tests for TypeChart multiplier math (design spec §2.3).

const D = DamageType.Type

var _chart: TypeChart


func before_each() -> void:
	_chart = TypeChart.new(TypeConfig.new())


func _make_type(
	affinities: Array = [],
	resistances: Array = [],
	vulnerabilities: Array = [],
	immunities: Array = [],
) -> CreatureTypeData:
	var t := CreatureTypeData.new()
	t.affinities.assign(affinities)
	t.resistances.assign(resistances)
	t.vulnerabilities.assign(vulnerabilities)
	t.immunities.assign(immunities)
	return t


# --- defaults ---------------------------------------------------------------


func test_default_config_matches_spec() -> void:
	var config := TypeConfig.new()
	assert_eq(config.vulnerable, 1.5)
	assert_eq(config.resist, 0.5)
	assert_eq(config.immune, 0.0)
	assert_eq(config.affinity, 1.25)
	assert_eq(config.clamp_min, 0.25)
	assert_eq(config.clamp_max, 3.0)


# --- single types -----------------------------------------------------------


func test_neutral_is_one() -> void:
	var defender := _make_type()
	assert_eq(_chart.get_multiplier([D.FIRE], [], [defender]), 1.0)


func test_vulnerable_single() -> void:
	var defender := _make_type([], [], [D.FIRE])
	assert_eq(_chart.get_multiplier([D.FIRE], [], [defender]), 1.5)


func test_resist_single() -> void:
	var defender := _make_type([], [D.FIRE])
	assert_eq(_chart.get_multiplier([D.FIRE], [], [defender]), 0.5)


func test_immune_single_is_zero() -> void:
	var defender := _make_type([], [], [], [D.POISON])
	assert_eq(_chart.get_multiplier([D.POISON], [], [defender]), 0.0)


func test_no_defender_types_is_neutral() -> void:
	assert_eq(_chart.get_multiplier([D.FIRE], [], []), 1.0)


# --- multiplication across dual types --------------------------------------


func test_dual_attack_types_multiply() -> void:
	# Flame Blade (Slashing + Fire) vs a defender vulnerable to both: 1.5 * 1.5
	var defender := _make_type([], [], [D.SLASHING, D.FIRE])
	assert_almost_eq(_chart.get_multiplier([D.SLASHING, D.FIRE], [], [defender]), 2.25, 0.0001)


func test_dual_attack_types_resist_and_vulnerable_cancel() -> void:
	var defender := _make_type([], [D.SLASHING], [D.FIRE])
	assert_almost_eq(_chart.get_multiplier([D.SLASHING, D.FIRE], [], [defender]), 0.75, 0.0001)


func test_dual_defender_types_multiply() -> void:
	var a := _make_type([], [], [D.COLD])
	var b := _make_type([], [], [D.COLD])
	assert_almost_eq(_chart.get_multiplier([D.COLD], [], [a, b]), 2.25, 0.0001)


func test_any_immunity_nullifies_dual_attack() -> void:
	# Accepted consequence (spec §2.3): immunity to one part nullifies the whole attack.
	var defender := _make_type([], [], [D.SLASHING], [D.FIRE])
	assert_eq(_chart.get_multiplier([D.SLASHING, D.FIRE], [], [defender]), 0.0)


# --- clamping ---------------------------------------------------------------


func test_clamped_to_max() -> void:
	# 1.5^4 = 5.0625 -> clamped to 3.0
	var a := _make_type([], [], [D.SLASHING, D.FIRE])
	var b := _make_type([], [], [D.SLASHING, D.FIRE])
	assert_eq(_chart.get_multiplier([D.SLASHING, D.FIRE], [], [a, b]), 3.0)


func test_clamped_to_min() -> void:
	# 0.5^4 = 0.0625 -> clamped to 0.25
	var a := _make_type([], [D.SLASHING, D.FIRE])
	var b := _make_type([], [D.SLASHING, D.FIRE])
	assert_eq(_chart.get_multiplier([D.SLASHING, D.FIRE], [], [a, b]), 0.25)


func test_immunity_is_not_clamped_up() -> void:
	var defender := _make_type([], [], [], [D.POISON])
	var cfg := TypeConfig.new()
	cfg.clamp_min = 0.5
	assert_eq(TypeChart.new(cfg).get_multiplier([D.POISON], [], [defender]), 0.0)


# --- affinity ---------------------------------------------------------------


func test_affinity_applies() -> void:
	var attacker := _make_type([D.FIRE])
	assert_eq(_chart.get_multiplier([D.FIRE], [attacker], [_make_type()]), 1.25)


func test_affinity_applies_only_once() -> void:
	# Two attacker types with affinity, dual-type attack matching both: still x1.25 once.
	var a := _make_type([D.FIRE, D.SLASHING])
	var b := _make_type([D.FIRE])
	assert_eq(_chart.get_multiplier([D.SLASHING, D.FIRE], [a, b], [_make_type()]), 1.25)


func test_affinity_without_matching_damage_type_does_nothing() -> void:
	var attacker := _make_type([D.COLD])
	assert_eq(_chart.get_multiplier([D.FIRE], [attacker], [_make_type()]), 1.0)


func test_affinity_combines_with_defense() -> void:
	var attacker := _make_type([D.FIRE])
	var defender := _make_type([], [], [D.FIRE])
	assert_almost_eq(_chart.get_multiplier([D.FIRE], [attacker], [defender]), 1.875, 0.0001)


func test_affinity_does_not_lift_immunity() -> void:
	var attacker := _make_type([D.POISON])
	var defender := _make_type([], [], [], [D.POISON])
	assert_eq(_chart.get_multiplier([D.POISON], [attacker], [defender]), 0.0)


# --- custom config ----------------------------------------------------------


func test_custom_config_values_are_used() -> void:
	var cfg := TypeConfig.new()
	cfg.vulnerable = 2.0
	var defender := _make_type([], [], [D.FIRE])
	assert_eq(TypeChart.new(cfg).get_multiplier([D.FIRE], [], [defender]), 2.0)
