extends GutTest
## Tests for Inventory and InventorySerializer (Obtaining beasts spec §5, §7).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _seal: SealData
var _warnings: Array[String] = []


func before_each() -> void:
	_seal = SealData.new()
	_seal.id = &"plain"
	_seal.price = 500
	_warnings = []


func _load(data: Dictionary) -> Inventory:
	return InventorySerializer.from_data(data, _warnings)


func test_earning_adds_coins() -> void:
	var inventory := Inventory.new(20)
	inventory.earn(100)
	inventory.earn(0)
	assert_eq(inventory.get_coins(), 120)


func test_buying_with_exactly_enough_coins() -> void:
	var inventory := Inventory.new(500)
	assert_true(inventory.can_buy(_seal))
	assert_true(inventory.buy(_seal))
	assert_eq(inventory.get_coins(), 0)
	assert_eq(inventory.count_of(&"plain"), 1)


func test_one_coin_too_few_changes_nothing() -> void:
	var inventory := Inventory.new(499)
	assert_false(inventory.can_buy(_seal))
	assert_false(inventory.buy(_seal))
	assert_eq(inventory.get_coins(), 499)
	assert_eq(inventory.count_of(&"plain"), 0)


func test_using_a_seal_takes_one_and_never_goes_below_0() -> void:
	var inventory := Inventory.new(0, {&"plain": 2})
	assert_true(inventory.use(_seal))
	assert_true(inventory.use(_seal))
	assert_false(inventory.use(_seal))
	assert_eq(inventory.count_of(&"plain"), 0)


func test_the_starting_inventory() -> void:
	var config := EconomyConfig.new()
	config.starting_coins = 7
	var inventory := Inventory.starting(config)
	assert_eq(inventory.get_coins(), 7)
	assert_eq(inventory.count_of(&"cracked"), 3)
	_seal.id = &"cracked"
	inventory.use(_seal)
	assert_eq(config.starting_seals[&"cracked"], 3, "the config is not touched")


func test_round_trip_keeps_unknown_seals() -> void:
	var data := InventorySerializer.to_data(Inventory.new(1234, {&"plain": 2, &"moon": 5}))
	var loaded := _load(Fx.json_round_trip(data))
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.get_coins(), 1234)
	assert_eq(loaded.count_of(&"plain"), 2)
	assert_eq(InventorySerializer.to_data(loaded), data)


func test_bad_coins_become_0_with_a_warning() -> void:
	for coins: Variant in [null, -5, "many", []]:
		_warnings = []
		var data := {"coins": coins, "seals": {}}
		if coins == null:
			data.erase("coins")
		assert_eq(_load(data).get_coins(), 0, str(coins))
		assert_eq(_warnings.size(), 1, str(coins))


func test_bad_seals_become_none_with_a_warning() -> void:
	for seals: Variant in [null, [], "three"]:
		_warnings = []
		assert_eq(_load({"coins": 1, "seals": seals}).get_seals(), {}, str(seals))
		assert_eq(_warnings.size(), 1, str(seals))


func test_a_bad_count_becomes_0_with_a_warning() -> void:
	var loaded := _load({"coins": 1, "seals": {"plain": -2, "fine": "x", "cracked": 3.0}})
	assert_eq(loaded.count_of(&"plain"), 0)
	assert_eq(loaded.count_of(&"fine"), 0)
	assert_eq(loaded.count_of(&"cracked"), 3)
	assert_eq(_warnings.size(), 2)


func test_a_fraction_is_cut_with_a_warning() -> void:
	var loaded := _load({"coins": 2.7, "seals": {"plain": 1.5}})
	assert_eq(loaded.get_coins(), 2)
	assert_eq(loaded.count_of(&"plain"), 1)
	assert_eq(_warnings.size(), 2)
