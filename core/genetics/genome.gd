class_name Genome
extends RefCounted
## The genes of one beast (Individual beasts spec §3): gene groups by id. A full genome has the
## groups of GeneGroups.layout(); groups it does not know (e.g. from a newer save) are kept as
## they are. The IV of a stat is the floored sum of the active alleles of its stat group.

## Group id (StringName) -> Array[Gene].
var _groups: Dictionary = {}


## A genome whose groups of [param layout] (group id -> gene count; empty =
## GeneGroups.layout()) are filled with random genes (spec §3.3).
static func random(rng: RandomNumberGenerator, layout: Dictionary = {}) -> Genome:
	var groups := layout if not layout.is_empty() else GeneGroups.layout()
	var genome := Genome.new()
	for id: StringName in groups:
		var genes: Array[Gene] = []
		for i in int(groups[id]):
			genes.append(Gene.random(rng))
		genome.set_group(id, genes)
	return genome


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


## The IV of [param stat] (a Stat.Type): floor of the sum of the active allele values of its
## stat group, 0–31; 0 when the group is missing.
func get_iv(stat: int) -> int:
	var total := 0.0
	for gene in get_group(GeneGroups.stat_group(stat)):
		total += gene.active.value
	return clampi(floori(total), 0, StatFormula.MAX_IV)


## The nine IVs in Stat.Type order.
func get_ivs() -> Array[int]:
	var ivs: Array[int] = []
	for stat in Stat.all():
		ivs.append(get_iv(stat))
	return ivs
