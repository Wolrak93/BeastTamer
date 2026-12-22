extends RefCounted
## Changes the genes of test beasts. Use via: const Genes = preload("res://tests/helpers/genes.gd")


## Breaks both alleles of the first [param count] genes of [param stat].
static func make_defective(beast: BeastInstance, stat: int, count: int) -> void:
	var genes := beast.genome.get_group(GeneGroups.stat_group(stat))
	for index in count:
		genes[index].active.broken = true
		genes[index].recessive.broken = true


## Gives gene group [param id] the value [param value] (0–31), with intact alleles.
static func set_value(genome: Genome, id: StringName, value: int) -> void:
	for gene in genome.get_group(id):
		gene.active = Allele.new(value / 4.0)
		gene.recessive = Allele.new()
