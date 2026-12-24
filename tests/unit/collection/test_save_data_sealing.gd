extends GutTest
## Tests for SaveData.seal_beast and the choice of the seal (Obtaining beasts spec §4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData
var _seals: Array[SealData]


func before_each() -> void:
	_save = Fx.save_of(["glutschwinge", "dornranke"], [1, 2])
	_save.inventory = Inventory.new(0, {&"cracked": 2, &"fine": 1})
	_seals = SealCatalog.load_seals()


func _seal(id: StringName) -> SealData:
	for seal in _seals:
		if seal.id == id:
			return seal
	return null


func _wild(level: int) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var species: BeastSpeciesData = load("res://data/species/dornranke.tres")
	return BeastInstance.create(
		species, level, rng, StatConfig.new(), XpConfig.new(), GeneticsConfig.new(), true
	)


func _ids(seals: Array[SealData]) -> Array:
	return seals.map(func(seal: SealData) -> StringName: return seal.id)


func test_a_sealed_beast_joins_with_a_new_id_and_keeps_everything_else() -> void:
	var beast := _wild(20)
	var before := BeastSerializer.to_data(beast)
	assert_true(_save.seal_beast(beast, _seal(&"cracked")), "exactly the maximum level")
	assert_eq(beast.id, 3)
	assert_same(_save.collection.find(3), beast)
	assert_eq(_save.inventory.count_of(&"cracked"), 1, "one stone is used up")
	assert_eq([beast.mother_id, beast.father_id], [0, 0])
	before["id"] = 3
	assert_eq(BeastSerializer.to_data(beast), before)
	assert_eq(_save.team, [1, 2] as Array[int], "it does not join the team")


func test_a_beast_is_sealed_only_once() -> void:
	var beast := _wild(5)
	assert_true(_save.seal_beast(beast, _seal(&"cracked")))
	assert_false(_save.seal_beast(beast, _seal(&"cracked")))
	assert_eq(_save.collection.size(), 3)
	assert_eq(_save.inventory.count_of(&"cracked"), 1)


func test_a_weak_or_missing_seal_changes_nothing() -> void:
	var beast := _wild(21)
	assert_false(_save.seal_beast(beast, _seal(&"cracked")), "one level too high")
	assert_false(_save.seal_beast(beast, _seal(&"plain")), "fits, but none is owned")
	assert_eq(beast.id, 0)
	assert_eq(_save.collection.size(), 2)
	assert_eq(_save.inventory.get_seals(), {&"cracked": 2, &"fine": 1})


func test_a_sealed_beast_survives_saving() -> void:
	var beast := _wild(12)
	_save.seal_beast(beast, _seal(&"cracked"))
	var data: Dictionary = Fx.json_round_trip(BeastSerializer.to_data(beast))
	assert_eq(int(data["id"]), 3)
	assert_eq(int(data["level"]), 12)


func test_owned_seals_that_fit_from_weak_to_strong() -> void:
	assert_eq(_ids(_save.inventory.owned_for(_seals, 20)), [&"cracked", &"fine"])
	assert_eq(_ids(_save.inventory.owned_for(_seals, 21)), [&"fine"])
	assert_eq(_ids(_save.inventory.owned_for(_seals, 101)), [])


func test_the_weakest_seal_for_a_level() -> void:
	for expected: Array in [[1, &"cracked"], [20, &"cracked"], [21, &"plain"], [256, &"royal"]]:
		assert_eq(SealCatalog.weakest_for(_seals, expected[0]).id, expected[1])
	assert_null(SealCatalog.weakest_for([] as Array[SealData], 1))
