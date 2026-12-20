extends GutTest
## Tests for SaveData and SaveSerializer (Individual beasts spec §6.2–§6.4).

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


## A save with beasts 1 (level 5) and 2 (level 12), a released beast 3, team [2, 1].
func _save() -> SaveData:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var save := SaveData.new()
	save.created_at = 1000
	save.played_at = 2000
	for level in [5, 12, 7]:
		save.collection.add(BeastInstance.create(_species, level, rng, _stats, _xp))
	save.collection.remove(3)
	save.team.assign([2, 1])
	return save


func _load(data: Variant) -> SaveData:
	return SaveSerializer.from_data(data, {&"pooled": _species}, _stats, _xp, _warnings)


func test_highest_level() -> void:
	assert_eq(SaveData.new().get_highest_level(), 0)
	assert_eq(_save().get_highest_level(), 12)


func test_to_data_writes_the_schema_and_the_beasts() -> void:
	var data := SaveSerializer.to_data(_save())
	assert_eq(data["schema_version"], SaveData.SCHEMA_VERSION)
	assert_eq(data["created_at"], 1000)
	assert_eq(data["played_at"], 2000)
	assert_eq(data["next_id"], 4)
	assert_eq(data["team"], [2, 1])
	assert_eq(data["beasts"].size(), 2)


func test_round_trip_through_json_keeps_the_save() -> void:
	var save := _save()
	var loaded := _load(Fx.json_round_trip(SaveSerializer.to_data(save)))
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.created_at, 1000)
	assert_eq(loaded.played_at, 2000)
	assert_eq(loaded.collection.size(), 2)
	assert_eq(loaded.collection.get_next_id(), 4, "released ids stay used")
	assert_eq(loaded.team, [2, 1] as Array[int])
	assert_eq(loaded.collection.find(2).level, 12)
	assert_eq(loaded.collection.find(1).get_ivs(), save.collection.find(1).get_ivs())


func test_data_that_is_not_a_save_is_corrupt() -> void:
	assert_null(_load("text"))
	assert_null(_load({"beasts": []}), "no schema version")
	assert_null(_load({"schema_version": 0, "beasts": []}))
	assert_null(_load({"schema_version": 1, "beasts": "none"}))


func test_a_newer_schema_is_refused() -> void:
	var data := SaveSerializer.to_data(_save())
	data["schema_version"] = SaveData.SCHEMA_VERSION + 1
	assert_null(_load(data))
	assert_gt(_warnings.size(), 0)


func test_a_beast_of_an_unknown_species_is_kept_raw_and_written_back() -> void:
	var data := SaveSerializer.to_data(_save())
	var stranger := {"id": 9, "species": "gone", "level": 40}
	data["beasts"].append(stranger)
	var loaded := _load(data)
	assert_eq(loaded.collection.size(), 2)
	assert_eq(loaded.unloaded_beasts, [stranger] as Array[Dictionary])
	var written: Array = SaveSerializer.to_data(loaded)["beasts"]
	assert_eq(written.size(), 3)
	assert_eq(written[2], stranger)


func test_a_beast_with_a_taken_id_is_kept_raw() -> void:
	var data := SaveSerializer.to_data(_save())
	var copy: Dictionary = data["beasts"][0].duplicate(true)
	data["beasts"].append(copy)
	var loaded := _load(data)
	assert_eq(loaded.collection.size(), 2)
	assert_eq(loaded.unloaded_beasts.size(), 1)
	assert_gt(_warnings.size(), 0)


func test_an_entry_that_is_not_a_dictionary_is_dropped() -> void:
	var data := SaveSerializer.to_data(_save())
	data["beasts"].append("junk")
	var loaded := _load(data)
	assert_eq(loaded.collection.size(), 2)
	assert_eq(loaded.unloaded_beasts.size(), 0)
	assert_eq(_warnings.size(), 1)


func test_team_ids_not_in_the_collection_become_empty_slots() -> void:
	var data := SaveSerializer.to_data(_save())
	data["team"] = [2, 77, "x"]
	var loaded := _load(data)
	assert_eq(loaded.team, [2, 0, 0] as Array[int])
	assert_eq(_warnings.size(), 2)


func test_a_schema_version_that_is_a_list_is_corrupt_not_a_script_error() -> void:
	assert_null(_load({"schema_version": [], "beasts": []}))
	assert_null(_load({"schema_version": [1, 2], "beasts": []}))
	assert_null(_load({"schema_version": [1], "beasts": []}))
	assert_eq(_warnings.size(), 3)


func test_team_entries_that_are_lists_become_empty_slots() -> void:
	var data := SaveSerializer.to_data(_save())
	data["team"] = [[], [1, 2], 1]
	var loaded := _load(data)
	assert_eq(loaded.team, [0, 0, 1] as Array[int])
	assert_eq(_warnings.size(), 2)


func test_a_beast_twice_in_the_team_keeps_the_first_slot() -> void:
	var data := SaveSerializer.to_data(_save())
	data["team"] = [1, 1, 2]
	var loaded := _load(data)
	assert_eq(loaded.team, [1, 0, 2] as Array[int])
	assert_eq(_warnings.size(), 1)


func test_a_team_that_is_not_a_list_is_reported() -> void:
	var data := SaveSerializer.to_data(_save())
	data["team"] = "1,2"
	var loaded := _load(data)
	assert_eq(loaded.team, [] as Array[int])
	assert_eq(_warnings.size(), 1)


func test_ids_of_raw_entries_stay_reserved() -> void:
	var data := SaveSerializer.to_data(_save())
	data.erase("next_id")
	data["beasts"].append({"id": 9, "species": "gone"})
	var loaded := _load(data)
	assert_eq(loaded.collection.get_next_id(), 10)
