class_name CombatConfig
extends Resource
## Global combat tuning values (design spec §3.4). Lives in data/combat_config.tres.

## Seconds a beast cannot be hit after starting a dodge dash.
@export var dodge_invulnerability: float = 0.35
## Cooldown of autonomous dodges (seconds).
@export var auto_dodge_cooldown: float = 3.0
## Cooldown of the player's "Dodge now!" order (seconds).
@export var dodge_now_cooldown: float = 8.0
## Meters a "Dodge now!" dash covers when no telegraph has to be escaped.
@export var dodge_distance: float = 3.5
