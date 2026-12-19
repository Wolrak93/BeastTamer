class_name StatConfig
extends Resource
## Tunable stat values (Combat model v2 spec §3.2–§4.2). Live values: data/stat_config.tres.

## Base value of an average beast: the reference that Speed, Reflex and the level factor
## compare against.
@export_range(1, 255) var reference_base: int = 100
## IV every beast uses until genes provide real ones (sub-project 2).
@export_range(0, 31) var iv_placeholder: int = 15
## Training value every beast uses until training exists (sub-project 2).
@export_range(0, 63) var training_placeholder: int = 0
## Damage multiplier at reference HP 100; scales the level factor (spec §4.2).
@export var damage_scale: float = 0.67
## Level of every battle beast until levels are chosen per team member.
@export_range(1, 256) var default_level: int = 128
