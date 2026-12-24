class_name CombatConfig
extends Resource
## Global combat tuning values (design spec §3.4, §4.1). Lives in data/combat_config.tres.

## Seconds a beast cannot be hit after starting a dodge dash.
@export var dodge_invulnerability: float = 0.35
## Cooldown of autonomous dodges (seconds).
@export var auto_dodge_cooldown: float = 3.0
## Cooldown of the player's "Dodge now!" order (seconds).
@export var dodge_now_cooldown: float = 8.0
## Meters a "Dodge now!" dash covers when no telegraph has to be escaped.
@export var dodge_distance: float = 3.5

## Seconds of "3, 2, 1" before a battle starts (0 = start at once).
@export var battle_countdown: float = 3.0

## Each heal a beast casts is this share of its previous heal (0.95 = 5 % weaker per use).
## Must stay below 1: that bounds a beast's total healing, so battles always end
## (Cycle 2 spec §5).
@export var heal_decay: float = 0.95

## A random enemy's base value sum differs from that of its own-team counterpart by at most this
## share (0.35 = 35 %, New game spec §7.2).
@export var random_strength_range: float = 0.35

@export_group("Focus slow motion")
## Real seconds of slow motion when the meter is full (it starts full).
@export var focus_capacity: float = 6.0
## Real seconds regained per real second while inactive (1 / 15 = 1 s per 15 s).
@export var focus_recharge_rate: float = 1.0 / 15.0
## Engine time scale while Focus is active.
@export var focus_time_scale: float = 0.3
## Real seconds needed to switch Focus on.
@export var focus_min_to_start: float = 0.5
