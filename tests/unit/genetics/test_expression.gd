extends GutTest
## Tests for the expression of genes (Breeding spec §4.1, §4.2): defective genes count 0, and the
## size and colour groups have a value like an IV.


func _gene(active: float, active_broken: bool, recessive_broken: bool) -> Gene:
	return Gene.new(Allele.new(active, active_broken), Allele.new(7.0, recessive_broken))


func test_an_intact_gene_expresses_its_active_allele() -> void:
	var gene := _gene(3.0, false, false)
	assert_false(gene.is_defective())
	assert_almost_eq(gene.get_expressed_value(), 3.0, 0.0001)


func test_one_broken_allele_changes_nothing() -> void:
	var gene := _gene(3.0, false, true)
	assert_false(gene.is_defective())
	assert_almost_eq(gene.get_expressed_value(), 3.0, 0.0001)


func test_a_gene_with_two_broken_alleles_counts_0() -> void:
	var gene := _gene(3.0, true, true)
	assert_true(gene.is_defective())
	assert_eq(gene.get_expressed_value(), 0.0)


func test_a_defective_gene_lowers_the_iv() -> void:
	var id := GeneGroups.stat_group(Stat.Type.SPEED)
	var genome := Genome.new()
	var genes: Array[Gene] = [
		_gene(3.0, true, true),
		_gene(3.0, false, false),
		_gene(3.0, false, true),
		_gene(3.0, false, false),
	]
	genome.set_group(id, genes)
	assert_eq(genome.get_iv(Stat.Type.SPEED), 9)
	assert_eq(genome.count_defective(id), 1)


func test_every_group_has_a_value() -> void:
	var genome := Genome.new()
	var genes: Array[Gene] = []
	for i in GeneGroups.APPEARANCE_GENES:
		genes.append(_gene(8.0, false, false))
	genome.set_group(GeneGroups.COLOUR, genes)
	assert_eq(genome.get_value(GeneGroups.COLOUR), 31)
	assert_eq(genome.get_value(GeneGroups.SIZE), 0, "a missing group")
	assert_eq(genome.count_defective(GeneGroups.SIZE), 0, "a missing group")


func test_appearance_group_ids_are_fixed() -> void:
	assert_eq(
		GeneGroups.appearance_groups(),
		[&"size", &"colour"] as Array[StringName],
		"persisted in save files: never change an id"
	)


func test_mending_leaves_one_broken_allele_and_keeps_the_values() -> void:
	var genome := Genome.new()
	var genes: Array[Gene] = [_gene(3.0, true, true), _gene(2.0, false, true)]
	genome.set_group(GeneGroups.SIZE, genes)
	genome.mend_defective_genes()
	assert_eq(genome.count_defective(GeneGroups.SIZE), 0)
	assert_eq(genome.get_value(GeneGroups.SIZE), 5)
	for gene in genome.get_group(GeneGroups.SIZE):
		assert_false(gene.active.broken)
		assert_true(gene.recessive.broken)
