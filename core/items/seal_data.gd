class_name SealData
extends Resource
## One kind of seal stone (Obtaining beasts spec §4). A stone binds one beast and is then used up.
## Lives in data/seals/. Checked by DataValidator.validate_seals.

## Persisted in save files: never change an id.
@export var id: StringName
@export var display_name: String
## The highest level this stone can bind.
@export_range(1, 256) var max_level: int = 1
## What the mage asks for it, in coins.
@export_range(1, 1000000) var price: int = 1


func can_bind(level: int) -> bool:
	return level <= max_level
