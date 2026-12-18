class_name TeamSetup
extends Resource
## One team of a battle: its beasts and who commands it.

## The line-up (any size). Spawn order = list order.
@export var beasts: Array[BeastSpeciesData] = []
## The AI trainer leading this team; empty = the player commands it.
@export var trainer: TrainerProfile
