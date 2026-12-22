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
@export_group("Appearance")
## Model scale at size value 0 and 31 (spec §6).
@export_range(0.1, 3.0, 0.01) var size_scale_min: float = 0.85
@export_range(0.1, 3.0, 0.01) var size_scale_max: float = 1.15
## Lowest colour value (0–31) that shows the special colour (spec §6).
@export_range(1, 31) var special_colour_min: int = 29
@export_group("Eggs")
## Real time in seconds until an egg can hatch (spec §7).
@export_range(0, 86400) var incubation_seconds: int = 3600
## Level of a newly hatched beast (spec §7).
@export_range(1, 256) var child_level: int = 1
