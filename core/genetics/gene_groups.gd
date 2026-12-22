class_name GeneGroups
extends RefCounted
## The gene groups of a full genome and their gene counts: one group per stat (Individual beasts
## spec §3.1) and the appearance groups size and colour (Breeding spec §4.1).

## Genes per stat group; their expressed values sum to the stat's IV.
const STAT_GENES := 4
## Genes per appearance group.
const APPEARANCE_GENES := 4
## Persisted in save files: never change an id.
const SIZE := &"size"
const COLOUR := &"colour"

## Persisted in save files: never change an id. Explicit rather than derived from the Stat.Type
## names, so renaming a stat keeps old saves readable.
const _STAT_GROUP_IDS := {
	Stat.Type.HP: &"stat_hp",
	Stat.Type.STRENGTH: &"stat_strength",
	Stat.Type.TOUGHNESS: &"stat_toughness",
	Stat.Type.PRECISION: &"stat_precision",
	Stat.Type.AGILITY: &"stat_agility",
	Stat.Type.WILLPOWER: &"stat_willpower",
	Stat.Type.RESOLVE: &"stat_resolve",
	Stat.Type.SPEED: &"stat_speed",
	Stat.Type.REFLEX: &"stat_reflex",
}


## The group id of [param stat] (a Stat.Type), e.g. &"stat_hp".
static func stat_group(stat: int) -> StringName:
	assert(_STAT_GROUP_IDS.has(stat), "Unknown stat %d" % stat)
	return _STAT_GROUP_IDS[stat]


## The groups that only change the look of a beast.
static func appearance_groups() -> Array[StringName]:
	return [SIZE, COLOUR] as Array[StringName]


## Every group of a full genome: group id (StringName) -> gene count (int).
static func layout() -> Dictionary:
	var groups := {}
	for stat in Stat.all():
		groups[stat_group(stat)] = STAT_GENES
	for id in appearance_groups():
		groups[id] = APPEARANCE_GENES
	return groups
