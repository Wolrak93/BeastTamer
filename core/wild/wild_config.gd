class_name WildConfig
extends Resource
## Tunable values of wild encounters (Obtaining beasts spec §3.2). Live values:
## data/wild_config.tres.

## The live values.
const PATH := "res://data/wild_config.tres"

## Chance for one wild beast instead of as many as the own team has.
@export_range(0.0, 1.0, 0.01) var single_chance: float = 0.4
## The level of a wild beast: the own average plus a random number from min to max.
@export_range(-50, 50) var level_offset_min: int = -2
@export_range(-50, 50) var level_offset_max: int = 1
## Share of its level that a wild beast gets on top (at least 1) when the own team has more beasts.
@export_range(0.0, 1.0, 0.01) var outnumbered_bonus: float = 0.1
