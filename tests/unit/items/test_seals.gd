extends GutTest
## Tests for SealData, SealCatalog and their validation (Obtaining beasts spec §4, §5).


func _seal(id: StringName, max_level: int, price: int) -> SealData:
	var seal := SealData.new()
	seal.id = id
	seal.display_name = String(id).capitalize()
	seal.max_level = max_level
	seal.price = price
	return seal


func _errors(seals: Array[SealData]) -> int:
	return DataValidator.validate_seals(seals).size()


func test_a_seal_binds_up_to_its_maximum_level() -> void:
	var seal := _seal(&"a", 20, 100)
	assert_true(seal.can_bind(1))
	assert_true(seal.can_bind(20))
	assert_false(seal.can_bind(21))


func test_the_catalog_lists_the_seals_from_weak_to_strong() -> void:
	var seals := SealCatalog.load_seals()
	assert_eq(
		seals.map(func(seal: SealData) -> StringName: return seal.id),
		[&"cracked", &"plain", &"fine", &"royal"]
	)
	assert_eq(seals.map(func(seal: SealData) -> int: return seal.max_level), [20, 50, 100, 256])
	assert_eq(seals.map(func(seal: SealData) -> int: return seal.price), [100, 500, 1500, 3500])


func test_the_seal_data_is_valid_and_covers_every_level() -> void:
	var seals := SealCatalog.load_seals()
	assert_eq(DataValidator.validate_seals(seals), [] as Array[String])
	assert_true(seals.back().can_bind(StatFormula.MAX_LEVEL))


func test_bad_seals_are_rejected() -> void:
	assert_eq(_errors([_seal(&"a", 20, 100), _seal(&"b", 256, 200)]), 0)
	assert_gt(_errors([]), 0, "no seals")
	assert_gt(_errors([_seal(&"", 256, 100)]), 0, "no id")
	assert_gt(_errors([_seal(&"a", 20, 100), _seal(&"a", 256, 200)]), 0, "same id twice")
	assert_gt(_errors([_seal(&"a", 256, 0)]), 0, "free")
	assert_gt(_errors([_seal(&"a", 0, 10), _seal(&"b", 256, 100)]), 0, "level 0")
	assert_gt(_errors([_seal(&"a", 257, 100)]), 0, "level 257")
	assert_gt(_errors([_seal(&"a", 20, 300), _seal(&"b", 256, 200)]), 0, "stronger but cheaper")
	assert_gt(_errors([_seal(&"a", 100, 100)]), 0, "nothing binds level 256")


func test_economy_config() -> void:
	var seals := SealCatalog.load_seals()
	var live: EconomyConfig = load(EconomyConfig.PATH)
	assert_eq(DataValidator.validate_economy_config(live, seals), [] as Array[String])
	assert_eq(live.coins_per_level, 10)
	assert_eq(live.starting_coins, 0)
	assert_eq(live.starting_seals, {&"cracked": 3} as Dictionary[StringName, int])
	for bad: Array in [
		["coins_per_level", -1],
		["starting_coins", -1],
		["starting_seals", {&"gone": 1} as Dictionary[StringName, int]],
		["starting_seals", {&"cracked": -1} as Dictionary[StringName, int]],
	]:
		var config := EconomyConfig.new()
		config.set(bad[0], bad[1])
		assert_eq(DataValidator.validate_economy_config(config, seals).size(), 1, str(bad))
