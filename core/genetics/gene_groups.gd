class_name GeneGroups
extends RefCounted
## The gene groups of a full genome and their gene counts (Individual beasts spec §3.1). In this
## sub-project: one group per stat with STAT_GENES genes. Breeding (sub-project 3) adds groups
## for size, colour tone and shininess here.

## Genes per stat group; their active alleles sum to the stat's IV.
const STAT_GENES := 4
const _STAT_PREFIX := "stat_"


## The group id of [param stat] (a Stat.Type): "stat_" + the lower-case stat name.
static func stat_group(stat: int) -> StringName:
	assert(stat >= 0 and stat < Stat.Type.size(), "Unknown stat %d" % stat)
	return StringName(_STAT_PREFIX + String(Stat.Type.keys()[stat]).to_lower())


## Every group of a full genome: group id (StringName) -> gene count (int).
static func layout() -> Dictionary:
	var groups := {}
	for stat in Stat.all():
		groups[stat_group(stat)] = STAT_GENES
	return groups
