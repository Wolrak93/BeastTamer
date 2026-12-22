class_name StatConfig
extends Resource
## Tunable stat values (Combat model v2 spec §3.2–§4.2). Live values: data/stat_config.tres.

## Base value of an average beast: the reference that Speed, Reflex and the level factor
## compare against.
@export_range(1, 255) var reference_base: int = 100
## IV of the reference (average) beast behind the level factor, Speed and Reflex rules (so it
## affects every beast), and of beasts without individual IVs (data/battles setups, training
## dummies, balance runs).
@export_range(0, 31) var iv_placeholder: int = 15
## Training value of beasts without individual training (data/battles setups, training dummies,
## balance runs).
@export_range(0, 63) var training_placeholder: int = 0
## Damage multiplier at reference HP 100; scales the level factor (spec §4.2).
@export var damage_scale: float = 0.67
## Level of a team member whose level is 0, and the start level of both teams in team select.
@export_range(1, 256) var default_level: int = 128

@export_group("Speed")
## Move speed (m/s) of a beast whose Speed equals the reference for its level (spec §3.4).
@export var base_move_speed: float = 4.4
## move speed = base_move_speed * (Speed / reference) ^ move_exponent, clamped.
@export var move_exponent: float = 0.8
@export var move_min: float = 2.5
@export var move_max: float = 6.5
## cooldown factor = 1 / (Speed / reference) ^ cooldown_exponent, clamped.
@export var cooldown_exponent: float = 0.5
@export var cooldown_min: float = 0.8
@export var cooldown_max: float = 1.2

@export_group("Training")
## Most training points one stat can hold (Individual beasts spec §4.1).
@export_range(0, 63) var training_max: int = 63
## Last level whose level-up still gives a training point (spec §4.2): 199 points in total.
@export_range(1, 256) var training_last_level: int = 200

@export_group("Ailments")
## Share of the finished stat that every defective gene costs (Breeding spec §5).
@export_range(0.0, 0.24, 0.01) var ailment_penalty: float = 0.1
