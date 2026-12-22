extends RefCounted
## Changes the genes of test beasts. Use via: const Genes = preload("res://tests/helpers/genes.gd")


## Breaks both alleles of the first [param count] genes of [param stat].
static func make_defective(beast: BeastInstance, stat: int, count: int) -> void:
	var genes := beast.genome.get_group(GeneGroups.stat_group(stat))
	for index in count:
		genes[index].active.broken = true
		genes[index].recessive.broken = true
