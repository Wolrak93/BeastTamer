class_name Roster
extends RefCounted
## The playable species: every BeastSpeciesData in data/species, sorted by id.
## Random team members are drawn from it.

const SPECIES_DIR := "res://data/species"
## The starters (Starter beasts spec §7). Not part of the roster.
const STARTER_DIR := "res://data/starters"
## The weak species of the first wild area (New game spec §4).
const EARLY_DIR := "res://data/early_species"


static func load_species(dir: String = SPECIES_DIR) -> Array[BeastSpeciesData]:
	var roster: Array[BeastSpeciesData] = []
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			roster.append(load(path) as BeastSpeciesData)
	roster.sort_custom(
		func(a: BeastSpeciesData, b: BeastSpeciesData) -> bool: return String(a.id) < String(b.id)
	)
	return roster
