extends SceneTree
## Prints the type tally (Combat model v2 spec §6.4): the spread per damage type and creature type
## from data/creature_types, and how many of the roster's abilities (basic attacks and pools) deal
## each damage type. Run via ./scripts/type_tally.ps1.

const CREATURE_TYPE_DIR := "res://data/creature_types"


func _init() -> void:
	var creature_types: Array[CreatureTypeData] = []
	for file in DirAccess.get_files_at(CREATURE_TYPE_DIR):
		var path := CREATURE_TYPE_DIR.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			creature_types.append(load(path) as CreatureTypeData)
	var abilities: Array[AbilityData] = []
	for species in Roster.load_species():
		abilities.append(species.basic_attack)
		abilities.append_array(species.ability_pool)
	print(TypeTally.report(creature_types, abilities))
	quit()
