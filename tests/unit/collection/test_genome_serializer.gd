extends GutTest
## Tests for GenomeSerializer (Individual beasts spec §6.3, §6.4).

const Fx = preload("res://tests/helpers/fixtures.gd")
## Godot's JSON parser can be off by one unit in the last digit of a 17-digit float.
const TOLERANCE := 1e-12


func _random_genome() -> Genome:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	return Genome.random(rng)


func test_to_data_lists_genes_as_four_values() -> void:
	var genome := Genome.new()
	var genes: Array[Gene] = [Gene.new(Allele.new(1.5), Allele.new(6.25, true))]
	genome.set_group(&"size", genes)
	assert_eq(GenomeSerializer.to_data(genome), {"size": [[1.5, false, 6.25, true]]})


func test_round_trip_through_json_keeps_every_allele() -> void:
	var genome := _random_genome()
	var top: Array[Gene] = [Gene.new(Allele.new(Allele.TOP_VALUE), Allele.new(0.0))]
	genome.set_group(&"colour_tone", top)
	var warnings: Array[String] = []
	var data: Variant = Fx.json_round_trip(GenomeSerializer.to_data(genome))
	var loaded := GenomeSerializer.from_data(data, warnings)
	assert_eq(warnings, [] as Array[String])
	assert_eq(loaded.get_group_ids().size(), genome.get_group_ids().size())
	var differences := 0
	for id in genome.get_group_ids():
		var original := genome.get_group(id)
		var copy := loaded.get_group(id)
		for i in original.size():
			if absf(original[i].active.value - copy[i].active.value) > TOLERANCE:
				differences += 1
			if absf(original[i].recessive.value - copy[i].recessive.value) > TOLERANCE:
				differences += 1
	assert_eq(differences, 0)
	assert_eq(loaded.get_ivs(), genome.get_ivs())


func test_broken_flags_survive() -> void:
	var genome := Genome.new()
	var genes: Array[Gene] = [Gene.new(Allele.new(2.0), Allele.new(3.0, true))]
	genome.set_group(&"stat_hp", genes)
	var warnings: Array[String] = []
	var data: Variant = Fx.json_round_trip(GenomeSerializer.to_data(genome))
	var loaded := GenomeSerializer.from_data(data, warnings)
	assert_true(loaded.get_group(&"stat_hp")[0].recessive.broken)
	assert_false(loaded.get_group(&"stat_hp")[0].active.broken)


func test_not_a_dictionary_gives_no_stat_genes_with_warnings() -> void:
	var warnings: Array[String] = []
	var loaded := GenomeSerializer.from_data("nonsense", warnings)
	assert_eq(loaded.get_group_ids(), GeneGroups.appearance_groups())
	assert_gt(warnings.size(), 0)


func test_malformed_genes_are_skipped() -> void:
	var data := _full_data()
	data["stat_speed"] = [[1.0, false, 2.0, false], "bad", [1.0, false]]
	var warnings: Array[String] = []
	var loaded := GenomeSerializer.from_data(data, warnings)
	assert_eq(loaded.get_group(&"stat_speed").size(), 1)
	assert_gt(warnings.size(), 0)


func test_out_of_range_alleles_are_clamped_and_reported() -> void:
	var data := _full_data()
	data["stat_reflex"] = [[9.5, false, -1.0, false], [1, false, 1, false]]
	data["stat_reflex"].append_array([[1, false, 1, false], [1, false, 1, false]])
	var warnings: Array[String] = []
	var loaded := GenomeSerializer.from_data(data, warnings)
	var gene: Gene = loaded.get_group(&"stat_reflex")[0]
	assert_almost_eq(gene.active.value, Allele.TOP_VALUE, 0.0000001)
	assert_eq(gene.recessive.value, 0.0)
	assert_eq(warnings.size(), 2, "one per out-of-range allele")


func test_a_stat_group_with_the_wrong_gene_count_is_reported() -> void:
	var data := _full_data()
	data["stat_hp"] = [[1.0, false, 1.0, false]]
	var warnings: Array[String] = []
	GenomeSerializer.from_data(data, warnings)
	assert_eq(warnings.size(), 1)


func test_unknown_groups_are_kept() -> void:
	var data := _full_data()
	data["shininess"] = [[7.0, false, 0.5, false]]
	var warnings: Array[String] = []
	var loaded := GenomeSerializer.from_data(data, warnings)
	assert_true(loaded.has_group(&"shininess"))
	assert_eq(warnings, [] as Array[String])


## Valid data for every group: four genes of [1, false, 1, false].
func _full_data() -> Dictionary:
	var data := {}
	var layout := GeneGroups.layout()
	for id: StringName in layout:
		var genes := []
		for i in int(layout[id]):
			genes.append([1.0, false, 1.0, false])
		data[String(id)] = genes
	return data
