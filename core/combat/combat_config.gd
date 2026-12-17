class_name CombatConfig
extends Resource
## Global combat tuning values (design spec §3.4). Lives in data/combat_config.tres.

## Seconds a beast cannot be hit after starting a dodge dash.
@export var dodge_invulnerability: float = 0.35
## Cooldown of autonomous dodges (seconds).
@export var auto_dodge_cooldown: float = 3.0
