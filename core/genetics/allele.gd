class_name Allele
extends RefCounted
## One allele of a gene (Individual beasts spec §3.1): a value 0 <= value < MAX_VALUE and whether
## it is broken. Random alleles are never broken; broken ones come with breeding (sub-project 3).

## Exclusive upper bound of an allele value.
const MAX_VALUE := 8.0
## Largest value an allele holds: just below MAX_VALUE, so the floored sum of four alleles (an
## IV) never reaches 32.
const TOP_VALUE := MAX_VALUE - 0.0001

var value: float
var broken: bool


## [param allele_value] is clamped to 0..TOP_VALUE.
func _init(allele_value: float = 0.0, is_broken: bool = false) -> void:
	value = clampf(allele_value, 0.0, TOP_VALUE)
	broken = is_broken


## An intact allele for [param unit] in 0..1 (a randf() result; 1.0 gives TOP_VALUE).
static func from_unit(unit: float) -> Allele:
	return Allele.new(unit * MAX_VALUE)


## An intact allele with a uniformly random value (spec §3.3).
static func random(rng: RandomNumberGenerator) -> Allele:
	return from_unit(rng.randf())
