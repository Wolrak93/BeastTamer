class_name Gene
extends RefCounted
## A pair of alleles (Individual beasts spec §2, §3.1): the active one is expressed (it counts
## for the IV), the recessive one is only passed on. A broken allele is always the recessive one
## while the other is intact.

var active: Allele
var recessive: Allele


## Missing alleles become intact zero alleles. When only [param active_allele] is broken, the
## two are swapped.
func _init(active_allele: Allele = null, recessive_allele: Allele = null) -> void:
	active = active_allele if active_allele != null else Allele.new()
	recessive = recessive_allele if recessive_allele != null else Allele.new()
	if active.broken and not recessive.broken:
		var broken := active
		active = recessive
		recessive = broken


## A gene of two random alleles (spec §3.3), each broken with [param broken_chance].
static func random(rng: RandomNumberGenerator, broken_chance: float = 0.0) -> Gene:
	return Gene.new(Allele.random(rng, broken_chance), Allele.random(rng, broken_chance))


## Whether both alleles are broken (Breeding spec §4.2).
func is_defective() -> bool:
	return active.broken and recessive.broken


## What the gene adds to the value of its group: the active allele's value, 0 when defective.
func get_expressed_value() -> float:
	return 0.0 if is_defective() else active.value
