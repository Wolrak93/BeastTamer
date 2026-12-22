class_name CreatureTypeData
extends Resource
## A creature type (beasts only) and how it relates to each damage type (design spec §2.2).
##
## Defense side: resist / vulnerable / immune. Attack side: affinity (STAB-like bonus).
## Lists hold DamageType.Type values. Contradictions (e.g. a type both resisted and
## vulnerable) are rejected by DataValidator; if present anyway, immunity wins, then
## vulnerability, then resistance.

enum Relation { NEUTRAL, RESIST, VULNERABLE, IMMUNE }
## Beasts whose types share a group can breed (Breeding spec §3.1). Stored as numbers in the data
## files: only append. NONE = not set, rejected by DataValidator.
enum BreedingGroup { NONE, NATURE, SCALED, MINERAL, ELEMENTAL, DARK }

@export var id: StringName
@export var display_name: String
@export var affinities: Array[DamageType.Type] = []
@export var resistances: Array[DamageType.Type] = []
@export var vulnerabilities: Array[DamageType.Type] = []
@export var immunities: Array[DamageType.Type] = []
@export var breeding_group: BreedingGroup = BreedingGroup.NONE


## How this creature type takes damage of the given type.
func get_relation(damage_type: DamageType.Type) -> Relation:
	if immunities.has(damage_type):
		return Relation.IMMUNE
	if vulnerabilities.has(damage_type):
		return Relation.VULNERABLE
	if resistances.has(damage_type):
		return Relation.RESIST
	return Relation.NEUTRAL


## Whether attacks of the given damage type get the affinity bonus.
func has_affinity(damage_type: DamageType.Type) -> bool:
	return affinities.has(damage_type)
