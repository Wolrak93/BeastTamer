extends GutTest
## Tests for BeastSerializer (Individual beasts spec §6.3, §6.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _species: BeastSpeciesData
var _stats: StatConfig
var _xp: XpConfig
var _warnings: Array[String] = []


func before_each() -> void:
	_species = Fx.species_with_pool(&"pooled", 6, 4)
	_stats = StatConfig.new()
	_xp = XpConfig.new()
	_warnings = []


func _beast(level: int) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var beast := BeastInstance.create(_species, level, rng, _stats, _xp)
	beast.id = 3
	return beast


func _load(data: Dictionary) -> BeastInstance:
	return BeastSerializer.from_data(data, {&"pooled": _species}, _stats, _xp, _warnings)


## The saved data of a level-5 beast with [param changes] applied.
func _data(changes: Dictionary = {}) -> Dictionary:
	var data := BeastSerializer.to_data(_beast(5))
	data.merge(changes, true)
	return data


func test_to_data_stores_ids_as_strings() -> void:
	var beast := _beast(5)
	beast.nickname = "Rocky"
	var data := BeastSerializer.to_data(beast)
	assert_eq(data["id"], 3)
	assert_eq(data["species"], "pooled")
	assert_eq(data["nickname"], "Rocky")
	assert_eq(data["level"], 5)
	assert_eq(data["xp"], 228)
	assert_eq(data["loadout"], ["pooled_0", "pooled_1", "pooled_2", "pooled_3"])
	assert_eq(data["training"].size(), 9)
	assert_true(data["genome"] is Dictionary)


func test_round_trip_through_json_keeps_the_beast() -> void:
	var beast := _beast(30)
	beast.nickname = "Spark"
	beast.set_focus(Stat.Type.SPEED, _stats)
	beast.loadout.assign([_species.ability_pool[5], _species.ability_pool[0]])
	var loaded := _load(Fx.json_round_trip(BeastSerializer.to_data(beast)))
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.id, 3)
	assert_same(loaded.species, _species)
	assert_eq(loaded.nickname, "Spark")
	assert_eq(loaded.level, 30)
	assert_eq(loaded.xp, beast.xp)
	assert_eq(loaded.training, beast.training)
	assert_eq(loaded.focus, Stat.Type.SPEED)
	assert_eq(loaded.banked_points, beast.banked_points)
	assert_eq(loaded.loadout, beast.loadout)
	assert_eq(loaded.get_ivs(), beast.get_ivs())


func test_unknown_species_gives_null() -> void:
	assert_null(_load(_data({"species": "gone"})))
	assert_eq(_warnings.size(), 1)


func test_a_missing_or_invalid_id_gives_null() -> void:
	assert_null(_load(_data({"id": 0})))
	assert_null(_load(_data({"id": "seven"})))
	assert_eq(_warnings.size(), 2)


func test_level_is_clamped() -> void:
	var loaded := _load(_data({"level": 300, "xp": 9536061}))
	assert_eq(loaded.level, 256)
	assert_gt(_warnings.size(), 0)


func test_xp_below_the_level_are_raised() -> void:
	var loaded := _load(_data({"xp": 0}))
	assert_eq(loaded.xp, 228)
	assert_eq(_warnings.size(), 1)


func test_xp_above_the_cap_are_lowered() -> void:
	var loaded := _load(_data({"xp": 99999999999}))
	assert_eq(loaded.xp, 9536061)


func test_training_becomes_nine_values_within_the_max() -> void:
	var loaded := _load(_data({"training": [99, 0, 0], "banked_points": 0}))
	assert_eq(loaded.training.size(), 9)
	assert_lte(loaded.training[0], _stats.training_max)
	assert_gt(_warnings.size(), 0)


func test_focus_out_of_range_becomes_the_first_focus_order_stat() -> void:
	var loaded := _load(_data({"focus": 42}))
	assert_eq(loaded.focus, Stat.Type.HP)
	assert_eq(_warnings.size(), 1)


func test_negative_banked_points_become_zero() -> void:
	var loaded := _load(_data({"banked_points": -3}))
	assert_eq(loaded.banked_points, 0)


func test_surplus_training_comes_off_the_banked_points_then_the_highest_value() -> void:
	var training := [10, 0, 0, 0, 0, 0, 0, 0, 0]
	var loaded := _load(_data({"training": training, "banked_points": 2}))
	assert_eq(loaded.banked_points, 0)
	assert_eq(loaded.training[Stat.Type.HP], 4, "level 5: budget 4")


func test_missing_training_points_flow_into_the_focus() -> void:
	var data := BeastSerializer.to_data(_beast(50))
	data["training"] = [0, 0, 0, 0, 0, 0, 0, 0, 0]
	data["banked_points"] = 0
	data["focus"] = Stat.Type.HP
	var loaded := _load(data)
	assert_eq(loaded.training[Stat.Type.HP], 49)
	assert_eq(loaded.banked_points, 0)
	assert_eq(_warnings.size(), 1)


func test_missing_training_points_stay_banked_when_the_focus_is_full() -> void:
	var data := BeastSerializer.to_data(_beast(100))
	data["training"] = [63, 0, 0, 0, 0, 0, 0, 0, 0]
	data["banked_points"] = 0
	data["focus"] = Stat.Type.HP
	var loaded := _load(data)
	assert_eq(loaded.training[Stat.Type.HP], 63)
	assert_eq(loaded.banked_points, 36, "level 100: budget 99")


func test_huge_and_fractional_numbers_are_clamped_and_reported() -> void:
	var huge := _load(_data({"level": 1e20, "xp": 1e300}))
	assert_eq(huge.level, 256)
	assert_eq(huge.xp, 9536061)
	_warnings.clear()
	var fractional := _load(_data({"level": 5.7}))
	assert_eq(fractional.level, 5)
	assert_eq(_warnings.size(), 1)


func test_a_training_value_that_is_not_a_number_is_reported() -> void:
	var training := ["x", 4, 0, 0, 0, 0, 0, 0, 0]
	var loaded := _load(_data({"training": training, "focus": Stat.Type.STRENGTH}))
	assert_eq(loaded.training[Stat.Type.HP], 0)
	assert_gt(_warnings.size(), 0)


func test_loadout_drops_unknown_duplicate_and_extra_entries() -> void:
	var loadout := ["pooled_1", "nope", "pooled_1", "pooled_2", "pooled_3", "pooled_4", "pooled_5"]
	var loaded := _load(_data({"loadout": loadout}))
	var ids := loaded.loadout.map(func(a: AbilityData) -> StringName: return a.id)
	assert_eq(ids, [&"pooled_1", &"pooled_2", &"pooled_3", &"pooled_4"])
	assert_eq(_warnings.size(), 3)


func test_an_empty_loadout_stays_the_default() -> void:
	var loaded := _load(_data({"loadout": []}))
	assert_true(loaded.loadout.is_empty())
	assert_eq(loaded.get_loadout(), _species.specials)


func test_a_nickname_that_is_not_text_becomes_empty() -> void:
	assert_eq(_load(_data({"nickname": 12})).nickname, "")


func test_to_int_accepts_ints_and_finite_floats() -> void:
	assert_eq(BeastSerializer.to_int(5, -1), 5)
	assert_eq(BeastSerializer.to_int(5.0, -1), 5)
	assert_eq(BeastSerializer.to_int("5", -1), -1)
	assert_eq(BeastSerializer.to_int(null, -1), -1)
	assert_eq(BeastSerializer.to_int(INF, -1), -1)
	assert_eq(BeastSerializer.to_int(1e20, -1), int(BeastSerializer.INT_LIMIT))
	assert_eq(BeastSerializer.to_int(-1e20, -1), -int(BeastSerializer.INT_LIMIT))
