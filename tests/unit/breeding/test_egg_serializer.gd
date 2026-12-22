extends GutTest
## Tests for eggs in the save file (Breeding spec §8.1, §8.3).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _species_by_id := {}
var _warnings: Array[String] = []
var _save: SaveData


func before_each() -> void:
	_warnings = []
	for species in Roster.load_species():
		_species_by_id[species.id] = species
	_save = Fx.save_of(["funkenwerk", "felsbrecher"], [1, 0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	_save.eggs.append(
		Breeding.breed(
			_save.collection.find(1),
			_save.collection.find(2),
			[],
			1000,
			rng,
			StatConfig.new(),
			XpConfig.new(),
			GeneticsConfig.new()
		)
	)


func _data() -> Dictionary:
	return Fx.json_round_trip(SaveSerializer.to_data(_save))


func _load(data: Dictionary) -> SaveData:
	return SaveSerializer.from_data(
		data, _species_by_id, StatConfig.new(), XpConfig.new(), _warnings
	)


## Godot's JSON parser rounds the last digit of some floats differently, so values are compared
## with a tiny tolerance.
func _assert_same_genes(actual: Dictionary, expected: Dictionary) -> void:
	assert_eq(actual.keys(), expected.keys())
	for group: String in expected:
		for index in GeneGroups.STAT_GENES:
			var gene: Array = actual[group][index]
			var other: Array = expected[group][index]
			assert_almost_eq(float(gene[0]), float(other[0]), 1e-9)
			assert_almost_eq(float(gene[2]), float(other[2]), 1e-9)
			assert_eq([gene[1], gene[3]], [other[1], other[3]])


func test_a_round_trip_keeps_the_egg() -> void:
	var data := _data()
	assert_false((data["eggs"][0]["child"] as Dictionary).has("id"), "it has none yet")
	var loaded := _load(data)
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.eggs.size(), 1)
	assert_eq(loaded.eggs[0].laid_at, 1000)
	assert_eq(loaded.get_bound_ids(), [1, 2] as Array[int])
	var before := BeastSerializer.to_data(_save.eggs[0].child)
	var after := BeastSerializer.to_data(loaded.eggs[0].child)
	_assert_same_genes(after["genome"], before["genome"])
	before.erase("genome")
	after.erase("genome")
	assert_eq_deep(after, before)


func test_a_loaded_egg_hatches_with_a_new_id() -> void:
	var loaded := _load(_data())
	var child := loaded.hatch(loaded.eggs[0], 4600, GeneticsConfig.new())
	assert_eq(child.id, 3)


func test_a_save_without_eggs_is_fine() -> void:
	var data := _data()
	data.erase("eggs")
	assert_eq(_load(data).eggs.size(), 0)
	assert_eq(_warnings, [] as Array[String])


func test_an_egg_whose_child_cannot_be_loaded_is_kept_raw() -> void:
	var data := _data()
	data["eggs"][0]["child"]["species"] = "gone"
	data["eggs"].append({"laid_at": 5, "child": "junk"})
	var loaded := _load(data)
	assert_eq(loaded.eggs.size(), 0)
	assert_eq(loaded.get_bound_ids(), [] as Array[int])
	assert_eq(_warnings.size(), 2)
	assert_eq_deep(SaveSerializer.to_data(loaded)["eggs"], data["eggs"])


func test_an_egg_without_a_time_is_ready() -> void:
	for bad: Variant in ["soon", -5, null]:
		_warnings = []
		var data := _data()
		data["eggs"][0]["laid_at"] = bad
		assert_eq(_load(data).eggs[0].laid_at, 0)
		assert_eq(_warnings.size(), 1)


func test_junk_in_place_of_eggs_is_reported() -> void:
	var data := _data()
	data["eggs"] = ["junk"]
	assert_eq(_load(data).eggs.size(), 0)
	data["eggs"] = "junk"
	assert_eq(_load(data).eggs.size(), 0)
	assert_eq(_warnings.size(), 2)


## Beasts of the collection still need an id.
func test_only_a_child_may_lack_its_id() -> void:
	var data := _data()
	data["beasts"][0].erase("id")
	assert_eq(_load(data).collection.size(), 1)
