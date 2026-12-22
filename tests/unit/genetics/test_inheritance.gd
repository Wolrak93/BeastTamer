extends GutTest
## Tests for Inheritance (Breeding spec §4.3).

const HP := &"stat_hp"

var _config: GeneticsConfig
var _rng: RandomNumberGenerator


func before_each() -> void:
	_config = GeneticsConfig.new()
	_config.mutation_chance = 0.0
	_rng = RandomNumberGenerator.new()
	_rng.seed = 31


## A full genome whose genes all have the given active and recessive allele.
func _uniform(
	active: float, recessive: float, active_broken: bool = false, recessive_broken: bool = false
) -> Genome:
	var genome := Genome.new()
	var layout := GeneGroups.layout()
	for id: StringName in layout:
		var genes: Array[Gene] = []
		for i in int(layout[id]):
			genes.append(
				Gene.new(
					Allele.new(active, active_broken), Allele.new(recessive, recessive_broken)
				)
			)
		genome.set_group(id, genes)
	return genome


func _child(mother: Genome, father: Genome) -> Genome:
	return Inheritance.child_genome(mother, father, _config, _rng)


## Every gene of [param genome].
func _all_genes(genome: Genome) -> Array[Gene]:
	var genes: Array[Gene] = []
	for id in genome.get_group_ids():
		genes.append_array(genome.get_group(id))
	return genes


func test_the_child_has_a_full_genome() -> void:
	var child := _child(_uniform(1.0, 1.0), _uniform(2.0, 2.0))
	var layout := GeneGroups.layout()
	assert_eq(child.get_group_ids().size(), layout.size())
	for id: StringName in layout:
		assert_eq(child.get_group(id).size(), layout[id], String(id))


func test_every_gene_has_one_allele_from_each_parent() -> void:
	var wrong := 0
	for gene in _all_genes(_child(_uniform(1.0, 2.0), _uniform(5.0, 6.0))):
		var low := minf(gene.active.value, gene.recessive.value)
		var high := maxf(gene.active.value, gene.recessive.value)
		if low > 2.5 or high < 4.5:
			wrong += 1
	assert_eq(wrong, 0)


func test_the_choices_are_even() -> void:
	var mother := _uniform(1.0, 2.0)
	var father := _uniform(5.0, 6.0)
	var total := 0
	var mother_active := 0
	var mothers_first := 0
	var fathers_first := 0
	for i in 50:
		for gene in _all_genes(_child(mother, father)):
			var from_mother := gene.active if gene.active.value < 4.0 else gene.recessive
			var from_father := gene.recessive if gene.active.value < 4.0 else gene.active
			total += 1
			mother_active += int(gene.active.value < 4.0)
			mothers_first += int(from_mother.value < 1.5)
			fathers_first += int(from_father.value < 5.5)
	assert_between(float(mother_active) / total, 0.46, 0.54, "which allele becomes active")
	assert_between(float(mothers_first) / total, 0.46, 0.54, "which allele the mother gives")
	assert_between(float(fathers_first) / total, 0.46, 0.54, "which allele the father gives")


func test_the_child_shares_no_allele_with_its_parents() -> void:
	var mother := _uniform(1.0, 1.0)
	var father := _uniform(5.0, 5.0)
	for gene in _all_genes(_child(mother, father)):
		gene.active.broken = true
		gene.recessive.broken = true
	for genome: Genome in [mother, father]:
		var broken := _all_genes(genome).filter(
			func(gene: Gene) -> bool: return gene.active.broken or gene.recessive.broken
		)
		assert_eq(broken.size(), 0)


func test_broken_alleles_never_heal() -> void:
	var child := _child(_uniform(1.0, 1.0, true, true), _uniform(5.0, 5.0))
	var wrong := 0
	for gene in _all_genes(child):
		# The mother gives only broken alleles: they are recessive next to the father's intact one.
		if gene.active.broken or not gene.recessive.broken or gene.active.value < 4.0:
			wrong += 1
	assert_eq(wrong, 0)


func test_two_carriers_have_a_quarter_of_defective_genes() -> void:
	var carrier := _uniform(1.0, 1.0, false, true)
	var defective := 0
	var total := 0
	for i in 50:
		for gene in _all_genes(_child(carrier, carrier)):
			defective += int(gene.is_defective())
			total += 1
	assert_between(float(defective) / total, 0.21, 0.29)


func test_the_mutation_chance_breaks_alleles() -> void:
	_config.mutation_chance = 0.1
	var broken := 0
	var total := 0
	for i in 50:
		for gene in _all_genes(_child(_uniform(1.0, 1.0), _uniform(5.0, 5.0))):
			broken += int(gene.active.broken) + int(gene.recessive.broken)
			total += 2
	assert_between(float(broken) / total, 0.08, 0.12)


func test_a_group_missing_in_a_parent_is_drawn_at_random() -> void:
	var child := _child(Genome.new(), _uniform(5.0, 5.0))
	assert_eq(child.get_group(HP).size(), GeneGroups.STAT_GENES)
	var unlike_father := _all_genes(child).filter(
		func(gene: Gene) -> bool: return not is_equal_approx(gene.active.value, 5.0)
	)
	assert_gt(unlike_father.size(), 0)
