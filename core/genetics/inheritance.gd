class_name Inheritance
extends RefCounted
## Builds the genome of a child from its parents' genomes (Breeding spec §4.3).


## A full genome (GeneGroups.layout()): per gene one random allele of each parent, copied, broken
## with GeneticsConfig.mutation_chance, and active or recessive at random. Gene makes a single
## broken allele the recessive one. Groups outside the layout are not inherited.
static func child_genome(
	mother: Genome, father: Genome, config: GeneticsConfig, rng: RandomNumberGenerator
) -> Genome:
	var child := Genome.new()
	var layout := GeneGroups.layout()
	for id: StringName in layout:
		var mother_genes := mother.get_group(id)
		var father_genes := father.get_group(id)
		var genes: Array[Gene] = []
		for index in int(layout[id]):
			var from_mother := _pass_on(mother_genes, index, config, rng)
			var from_father := _pass_on(father_genes, index, config, rng)
			if rng.randf() < 0.5:
				genes.append(Gene.new(from_mother, from_father))
			else:
				genes.append(Gene.new(from_father, from_mother))
		child.set_group(id, genes)
	return child


## A new allele: a copy of one of the two alleles of gene [param index] that may break, or a random
## intact one when the parent lacks the gene. Broken alleles never heal.
static func _pass_on(
	genes: Array[Gene], index: int, config: GeneticsConfig, rng: RandomNumberGenerator
) -> Allele:
	if index >= genes.size():
		return Allele.random(rng)
	var gene := genes[index]
	var source := gene.active if rng.randf() < 0.5 else gene.recessive
	return Allele.new(source.value, source.broken or rng.randf() < config.mutation_chance)
