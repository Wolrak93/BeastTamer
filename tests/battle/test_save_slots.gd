extends GutTest
## Tests for SaveSlots and SlotInfo (Individual beasts spec §6.3–§6.6, §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OldSaves = preload("res://tests/helpers/old_saves.gd")

var _dir := ""
var _slots: SaveSlots
var _warnings: Array[String] = []


func before_each() -> void:
	_dir = Fx.temp_dir("save_slots")
	_warnings = []
	_slots = SaveSlots.new(SaveStore.new(_dir), Roster.load_all(), StatConfig.new(), XpConfig.new())
	_slots.warning_sink = func(text: String) -> void: _warnings.append(text)


func after_each() -> void:
	Fx.remove_dir(_dir)


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	return rng


func _starter() -> BeastSpeciesData:
	return load("res://data/starters/wirrauge.tres") as BeastSpeciesData


func test_an_empty_slot() -> void:
	var info := _slots.get_info(1)
	assert_eq(info.slot, 1)
	assert_eq(info.state, SlotInfo.State.EMPTY)
	assert_null(_slots.load_save(1))
	assert_eq(_warnings, [] as Array[String])


func test_create_writes_a_new_game() -> void:
	var save := _slots.create(2, _starter(), "Pip", 2, 7000, _rng())
	assert_not_null(save)
	assert_eq(save.collection.size(), 1)
	assert_eq(save.team.size(), 2)
	var info := _slots.get_info(2)
	assert_eq(info.state, SlotInfo.State.OK)
	assert_eq(info.beast_count, 1)
	assert_eq(info.highest_level, 5)
	assert_eq(info.played_at, 7000)
	assert_eq(_warnings, [] as Array[String], "the real roster saves and loads cleanly")


func test_create_refuses_a_slot_that_holds_a_file() -> void:
	_slots.create(1, _starter(), "Pip", 2, 7000, _rng())
	assert_null(_slots.create(1, _starter(), "Pip", 2, 8000, _rng()))
	assert_eq(_slots.get_info(1).played_at, 7000)


func test_load_returns_what_was_written() -> void:
	var save := _slots.create(1, _starter(), "Pip", 2, 7000, _rng())
	var loaded := _slots.load_save(1)
	assert_eq(loaded.collection.size(), save.collection.size())
	assert_eq(loaded.collection.find(1).get_ivs(), save.collection.find(1).get_ivs())
	assert_eq(loaded.team, save.team)
	assert_eq(_warnings, [] as Array[String], "the real roster saves and loads cleanly")


func test_write_sets_played_at() -> void:
	var save := _slots.create(1, _starter(), "Pip", 2, 7000, _rng())
	save.collection.find(1).nickname = "Ash"
	assert_eq(_slots.write(1, save, 9000), OK)
	assert_eq(save.played_at, 9000)
	var loaded := _slots.load_save(1)
	assert_eq(loaded.played_at, 9000)
	assert_eq(loaded.collection.find(1).nickname, "Ash")


func test_a_corrupt_slot() -> void:
	var file := FileAccess.open(_slots.store.slot_path(3), FileAccess.WRITE)
	file.store_string('{"schema_version": 99, "beasts": []}')
	file.close()
	assert_eq(_slots.get_info(3).state, SlotInfo.State.CORRUPT)
	assert_null(_slots.load_save(3))
	assert_gt(_warnings.size(), 0, "load warnings go to the sink")
	assert_null(_slots.create(3, _starter(), "Pip", 2, 7000, _rng()), "never overwritten silently")


func test_delete() -> void:
	_slots.create(2, _starter(), "Pip", 2, 7000, _rng())
	assert_eq(_slots.delete(2), OK)
	assert_eq(_slots.get_info(2).state, SlotInfo.State.EMPTY)


func test_slot_info_is_quiet_and_loading_reports_invalid_json() -> void:
	var file := FileAccess.open(_slots.store.slot_path(1), FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	assert_eq(_slots.get_info(1).state, SlotInfo.State.CORRUPT)
	assert_eq(_warnings, [] as Array[String], "looking at a slot reports nothing")
	assert_null(_slots.load_save(1))
	assert_eq(_warnings.size(), 1)
	assert_string_contains(_warnings[0], "JSON")


func test_new_games_and_old_saves_get_the_given_starting_goods() -> void:
	var economy := EconomyConfig.new()
	economy.starting_coins = 77
	economy.starting_seals = {&"fine": 2} as Dictionary[StringName, int]
	_slots = SaveSlots.new(
		_slots.store, Roster.load_all(), StatConfig.new(), XpConfig.new(), null, economy
	)
	_slots.create(1, _starter(), "Pip", 2, 7000, _rng())
	var old := OldSaves.as_version_2(SaveSerializer.to_data(Fx.save_of(["dornranke"], [1])))
	_slots.store.write(2, old)
	for slot in [1, 2]:
		var inventory := _slots.load_save(slot).inventory
		assert_eq(inventory.get_coins(), 77, "slot %d" % slot)
		assert_eq(inventory.get_seals(), {&"fine": 2}, "slot %d" % slot)


func test_a_beast_of_every_species_survives_saving() -> void:
	_slots = SaveSlots.new(SaveStore.new(_dir), Roster.load_all(), StatConfig.new(), XpConfig.new())
	_slots.warning_sink = func(text: String) -> void: _warnings.append(text)
	var save := StarterCollection.create_save(
		Roster.load_all(), 2, 7000, _rng(), StatConfig.new(), XpConfig.new()
	)
	_slots.write(1, save, 7000)
	assert_eq(_slots.load_save(1).collection.size(), 15)
	assert_eq(_warnings, [] as Array[String])
