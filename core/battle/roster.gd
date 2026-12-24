class_name Roster
extends RefCounted
## The playable species, sorted by id. They live in three folders (New game spec §4), because data
## tests and balance runs treat each as a group; the game itself uses [method load_all].

## The six test beasts with 900 base points each.
const SPECIES_DIR := "res://data/species"
## The five starters (Starter beasts spec §7).
const STARTER_DIR := "res://data/starters"
## The weak species of the first wild area (New game spec §4).
const EARLY_DIR := "res://data/early_species"


## Every playable species. Saves must know all of them, or their beasts cannot be loaded.
static func load_all() -> Array[BeastSpeciesData]:
	var roster := load_species(SPECIES_DIR)
	roster.append_array(load_species(STARTER_DIR))
	roster.append_array(load_species(EARLY_DIR))
	_sort(roster)
	return roster


## The species in one folder.
static func load_species(dir: String = SPECIES_DIR) -> Array[BeastSpeciesData]:
	var roster: Array[BeastSpeciesData] = []
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			roster.append(load(path) as BeastSpeciesData)
	_sort(roster)
	return roster


static func _sort(roster: Array[BeastSpeciesData]) -> void:
	roster.sort_custom(
		func(a: BeastSpeciesData, b: BeastSpeciesData) -> bool: return String(a.id) < String(b.id)
	)
