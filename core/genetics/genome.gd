class_name Genome
extends RefCounted
## The genes of one beast (Individual beasts spec §3): gene groups by id. A full genome has the
## groups of GeneGroups.layout(); groups it does not know (e.g. from a newer save) are kept as
## they are. The IV of a stat is the value of its stat group.

## Group id (StringName) -> Array[Gene].
var _groups: Dictionary = {}


## A genome whose groups of [param layout] (group id -> gene count; empty =
## GeneGroups.layout()) are filled with random genes (spec §3.3); each allele is broken with
## [param broken_chance] (Breeding spec §4.4).
static func random(
	rng: RandomNumberGenerator, layout: Dictionary = {}, broken_chance: float = 0.0
) -> Genome:
	var groups := layout if not layout.is_empty() else GeneGroups.layout()
	var genome := Genome.new()
	for id: StringName in groups:
		genome.set_group(id, random_genes(rng, int(groups[id]), broken_chance))
	return genome


## [param count] random genes for one group.
static func random_genes(
	rng: RandomNumberGenerator, count: int, broken_chance: float = 0.0
) -> Array[Gene]:
	var genes: Array[Gene] = []
	for i in count:
		genes.append(Gene.random(rng, broken_chance))
	return genes


## Sets the genes of group [param id]; the genome keeps its own array (the genes are shared).
func set_group(id: StringName, genes: Array[Gene]) -> void:
	_groups[id] = genes.duplicate()


## A copy of the genes of group [param id]; empty when the group is missing.
func get_group(id: StringName) -> Array[Gene]:
	var genes: Array[Gene] = []
	if _groups.has(id):
		genes.assign(_groups[id])
	return genes


func has_group(id: StringName) -> bool:
	return _groups.has(id)


## The ids of every group, in the order they were set.
func get_group_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_groups.keys())
	return ids


## The value of group [param id]: the floored sum of its genes' expressed values, 0–31; 0 when the
## group is missing.
func get_value(id: StringName) -> int:
	var total := 0.0
	for gene in get_group(id):
		total += gene.get_expressed_value()
	return clampi(floori(total), 0, StatFormula.MAX_IV)


## How many genes of group [param id] are defective (Breeding spec §4.2).
func count_defective(id: StringName) -> int:
	var count := 0
	for gene in get_group(id):
		if gene.is_defective():
			count += 1
	return count


## Makes the active allele of every defective gene intact, so the genome only carries hidden broken
## alleles (Breeding spec §4.4). Changes the genes in place.
func mend_defective_genes() -> void:
	for id in get_group_ids():
		for gene in get_group(id):
			if gene.is_defective():
				gene.active.broken = false


## The IV of [param stat] (a Stat.Type), 0–31.
func get_iv(stat: int) -> int:
	return get_value(GeneGroups.stat_group(stat))


## The nine IVs in Stat.Type order.
func get_ivs() -> Array[int]:
	var ivs: Array[int] = []
	for stat in Stat.all():
		ivs.append(get_iv(stat))
	return ivs


## The number of defective genes per stat, in Stat.Type order (Breeding spec §5).
func get_stat_defects() -> Array[int]:
	var defects: Array[int] = []
	for stat in Stat.all():
		defects.append(count_defective(GeneGroups.stat_group(stat)))
	return defects
