class_name WildAreaData
extends Resource
## An area with wild beasts (Obtaining beasts spec §3.1). Lives in data/wild_areas/. Checked by
## DataValidator.validate_wild_area.

@export var id: StringName
@export var display_name: String
## Wild beasts here are never below or above these levels.
@export_range(1, 256) var level_min: int = 1
@export_range(1, 256) var level_max: int = 256
## Who lives here; every species appears with the same chance.
@export var species: Array[BeastSpeciesData] = []
