extends GutTest
## Tests for sex, ancestry and appearance genes in BeastSerializer (Breeding spec §8.1, §8.3).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _species: BeastSpeciesData
var _warnings: Array[String] = []


func before_each() -> void:
	_species = Fx.species_with_pool(&"pooled", 6, 4)
	_warnings = []


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	return rng


## The saved data of a level-5 male with ancestors, with [param changes] applied.
func _data(changes: Dictionary = {}) -> Dictionary:
	var beast := BeastInstance.create(_species, 5, _rng(), StatConfig.new(), XpConfig.new())
	beast.id = 9
	beast.sex = Sex.Type.MALE
	beast.mother_id = 3
	beast.father_id = 4
	beast.grandparent_ids = [1, 2, 0, 0] as Array[int]
	var data := BeastSerializer.to_data(beast)
	data.merge(changes, true)
	return data


func _load(data: Dictionary) -> BeastInstance:
	return BeastSerializer.from_data(
		data, {&"pooled": _species}, StatConfig.new(), XpConfig.new(), _warnings, _rng()
	)


func test_round_trip_keeps_sex_ancestry_and_appearance() -> void:
	var data := _data()
	assert_eq(data["sex"], "male")
	var loaded := _load(Fx.json_round_trip(data))
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.sex, Sex.Type.MALE)
	assert_eq(loaded.mother_id, 3)
	assert_eq(loaded.father_id, 4)
	assert_eq(loaded.grandparent_ids, [1, 2, 0, 0] as Array[int])
	for id in GeneGroups.appearance_groups():
		assert_eq(loaded.genome.get_group(id).size(), GeneGroups.APPEARANCE_GENES)


func test_a_missing_or_unknown_sex_is_drawn_anew() -> void:
	for raw: Variant in [null, "other", 1]:
		_warnings.clear()
		var loaded := _load(_data({"sex": raw}))
		assert_true(Sex.matches(loaded.sex, _species))
		assert_eq(_warnings.size(), 1)


func test_a_sex_that_does_not_match_the_species_is_replaced() -> void:
	var data := _data()
	_species.genderless = true
	assert_eq(_load(data).sex, Sex.Type.NONE)
	assert_eq(_warnings.size(), 1)


func test_bad_ancestor_ids_become_unknown() -> void:
	var loaded := _load(_data({"mother_id": -3, "father_id": "x"}))
	assert_eq(loaded.mother_id, 0)
	assert_eq(loaded.father_id, 0)
	assert_eq(_warnings.size(), 2)


func test_bad_grandparents_become_unknown() -> void:
	var loaded := _load(_data({"grandparent_ids": [5, -1, "x", 6]}))
	assert_eq(loaded.grandparent_ids, [5, 0, 0, 6] as Array[int])
	assert_eq(_warnings.size(), 2)
	_warnings.clear()
	loaded = _load(_data({"grandparent_ids": [5]}))
	assert_eq(loaded.grandparent_ids, [0, 0, 0, 0] as Array[int])
	assert_eq(_warnings.size(), 1)


func test_an_incomplete_appearance_group_is_filled_with_intact_genes() -> void:
	var data := _data()
	(data["genome"] as Dictionary).erase("size")
	data["genome"]["colour"] = [[1.0, true, 1.0, true]]
	var loaded := _load(data)
	assert_eq(_warnings.size(), 2)
	for id in GeneGroups.appearance_groups():
		var genes := loaded.genome.get_group(id)
		assert_eq(genes.size(), GeneGroups.APPEARANCE_GENES)
		for gene in genes:
			assert_false(gene.active.broken or gene.recessive.broken)
