class_name XpConfig
extends Resource
## Tunable XP values (Individual beasts spec §5). Live values: data/xp_config.tres.

## The live values.
const PATH := "res://data/xp_config.tres"

@export_group("Curve")
## total_xp(level) = floor(curve_scale · level ^ curve_exponent) − floor(curve_scale) (spec §5.1).
@export var curve_scale: float = 3.0
@export var curve_exponent: float = 2.7

@export_group("Battle")
## XP per level of a defeated enemy at equal level (spec §5.2).
@export var xp_per_level: float = 50.0
## The ratio enemy level / own level is raised to this power, then clamped to
## ratio_min..ratio_max: stronger enemies give more XP, much weaker ones little.
@export var ratio_exponent: float = 1.0
@export var ratio_min: float = 0.25
@export var ratio_max: float = 2.0
## Multiplies the XP of a won battle.
@export var win_bonus: float = 1.5

@export_group("Collection")
## Level of the beasts of a new game (spec §6.6).
@export_range(1, 256) var starter_level: int = 5
