class_name EconomyConfig
extends Resource
## Tunable economy values (Obtaining beasts spec §5). Live values: data/economy_config.tres.

## The live values.
const PATH := "res://data/economy_config.tres"

## Coins per level of every defeated enemy in a won trainer battle.
@export_range(0, 1000) var coins_per_level: int = 10

@export_group("New game")
@export_range(0, 1000000) var starting_coins: int = 0
## SealData id -> number of stones.
@export var starting_seals: Dictionary[StringName, int] = {&"cracked": 3}
