class_name TypeConfig
extends Resource
## Tunable type-system multipliers (design spec §2.3). Live values: data/type_config.tres.

@export var vulnerable: float = 1.5
@export var resist: float = 0.5
@export var immune: float = 0.0
@export var affinity: float = 1.25
## Lower bound for the final multiplier; does not apply when an immunity yields 0.
@export var clamp_min: float = 0.25
@export var clamp_max: float = 3.0
