class_name GeneticsConfig
extends Resource
## Tunable genetics values (Breeding spec §4.5). Live values: data/genetics_config.tres.

## The live values.
const PATH := "res://data/genetics_config.tres"

@export_group("Defects")
## Chance that an inherited allele breaks (spec §4.3).
@export_range(0.0, 1.0, 0.001) var mutation_chance: float = 0.01
## Chance that an allele of a newly generated beast is broken (spec §4.4).
@export_range(0.0, 1.0, 0.001) var wild_broken_chance: float = 0.05
