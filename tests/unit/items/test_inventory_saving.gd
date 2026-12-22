extends GutTest
## Tests for coins and seals in the save file, schema version 3 (Obtaining beasts spec §7).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OldSaves = preload("res://tests/helpers/old_saves.gd")

var _warnings: Array[String] = []


func before_each() -> void:
	_warnings = []


func _data(inventory: Inventory) -> Dictionary:
	var save := Fx.save_of(["glutschwinge", "dornranke"], [1, 2])
	save.inventory = inventory
	return SaveSerializer.to_data(save)


func _load(data: Dictionary, economy: EconomyConfig = null) -> SaveData:
	var species := {}
	for entry in Roster.load_species():
		species[entry.id] = entry
	return SaveSerializer.from_data(
		Fx.json_round_trip(data),
		species,
		StatConfig.new(),
		XpConfig.new(),
		_warnings,
		null,
		economy
	)


func test_round_trip() -> void:
	var loaded := _load(_data(Inventory.new(250, {&"cracked": 1, &"royal": 2})))
	assert_eq(_warnings, [] as Array[String])
	assert_false(loaded.migrated)
	assert_eq(loaded.inventory.get_coins(), 250)
	assert_eq(loaded.inventory.count_of(&"cracked"), 1)
	assert_eq(loaded.inventory.count_of(&"royal"), 2)


func test_older_saves_get_the_starting_goods() -> void:
	var economy := EconomyConfig.new()
	economy.starting_coins = 40
	var data := _data(Inventory.new(999))
	for old: Dictionary in [OldSaves.as_version_1(data), OldSaves.as_version_2(data)]:
		var version: int = old["schema_version"]
		var loaded := _load(old, economy)
		assert_eq(_warnings, [] as Array[String], "version %d" % version)
		assert_true(loaded.migrated)
		assert_eq(loaded.inventory.get_coins(), 40)
		assert_eq(loaded.inventory.count_of(&"cracked"), 3)
		assert_eq(loaded.collection.size(), 2)


func test_a_version_2_save_keeps_the_sex_of_its_beasts() -> void:
	var save := Fx.save_of(["glutschwinge", "dornranke", "aschmotte"], [1])
	var loaded := _load(OldSaves.as_version_2(SaveSerializer.to_data(save)))
	for beast in save.collection.get_beasts():
		assert_eq(loaded.collection.find(beast.id).sex, beast.sex)


func test_a_current_save_without_the_entries_gets_nothing() -> void:
	var data := _data(Inventory.new(5))
	data.erase("coins")
	data.erase("seals")
	var loaded := _load(data)
	assert_eq(loaded.inventory.get_coins(), 0)
	assert_eq(loaded.inventory.get_seals(), {})
	assert_eq(_warnings.size(), 2)


func test_a_new_game_has_the_starting_goods() -> void:
	var rng := RandomNumberGenerator.new()
	var economy := EconomyConfig.new()
	economy.starting_coins = 12
	var save := StarterCollection.create_save(
		Roster.load_species(), 2, 0, rng, StatConfig.new(), XpConfig.new(), null, economy
	)
	assert_eq(save.inventory.get_coins(), 12)
	assert_eq(save.inventory.count_of(&"cracked"), 3)
