extends GutTest
## Tests for loading schema version 1 saves (Breeding spec §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OldSaves = preload("res://tests/helpers/old_saves.gd")

var _species_by_id := {}
var _warnings: Array[String] = []


func before_each() -> void:
	_warnings = []
	_species_by_id = {}
	for species in Roster.load_species():
		_species_by_id[species.id] = species


func _old_data() -> Dictionary:
	var save := Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [2, 1], 30)
	return Fx.json_round_trip(OldSaves.as_version_1(SaveSerializer.to_data(save)))


func _load(data: Dictionary) -> SaveData:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	return SaveSerializer.from_data(
		data, _species_by_id, StatConfig.new(), XpConfig.new(), _warnings, rng
	)


func test_an_old_save_loads_without_warnings_and_is_marked() -> void:
	var loaded := _load(_old_data())
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.collection.size(), 3)
	assert_eq(loaded.team, [2, 1] as Array[int])
	assert_true(loaded.migrated)


func test_a_current_save_is_not_marked() -> void:
	var save := Fx.save_of(["glutschwinge"], [1])
	var loaded := _load(Fx.json_round_trip(SaveSerializer.to_data(save)))
	assert_false(loaded.migrated)
	assert_eq(SaveData.SCHEMA_VERSION, 3)


func test_the_beasts_keep_what_they_had() -> void:
	var original := Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [2, 1], 30)
	var loaded := _load(_old_data())
	for beast in original.collection.get_beasts():
		var copy := loaded.collection.find(beast.id)
		assert_eq(copy.get_ivs(), beast.get_ivs())
		assert_eq(copy.level, beast.level)
		assert_eq(copy.xp, beast.xp)
		assert_eq(copy.training, beast.training)
		assert_eq(copy.loadout, beast.loadout)


func test_the_beasts_get_a_sex_and_intact_appearance_genes() -> void:
	for beast in _load(_old_data()).collection.get_beasts():
		assert_true(Sex.matches(beast.sex, beast.species), String(beast.species.id))
		assert_eq(beast.mother_id, 0)
		assert_eq(beast.grandparent_ids, [0, 0, 0, 0] as Array[int])
		for id in GeneGroups.appearance_groups():
			var genes := beast.genome.get_group(id)
			assert_eq(genes.size(), GeneGroups.APPEARANCE_GENES)
			for gene in genes:
				assert_false(gene.active.broken or gene.recessive.broken)


func test_a_beast_of_an_unknown_species_stays_as_it_is() -> void:
	var data := _old_data()
	var stranger := {"id": 40, "species": "gone", "level": 7}
	data["beasts"].append(stranger)
	assert_eq(_load(data).unloaded_beasts, [stranger] as Array[Dictionary])


func test_the_given_data_is_not_changed() -> void:
	var data := _old_data()
	var before := data.duplicate(true)
	_load(data)
	assert_eq(data, before)
