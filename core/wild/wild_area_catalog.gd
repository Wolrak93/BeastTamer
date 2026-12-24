class_name WildAreaCatalog
extends RefCounted
## Every WildAreaData in data/wild_areas, from the lowest to the highest levels.

const AREAS_DIR := "res://data/wild_areas"


static func load_areas(dir: String = AREAS_DIR) -> Array[WildAreaData]:
	var areas: Array[WildAreaData] = []
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			areas.append(load(path) as WildAreaData)
	areas.sort_custom(
		func(a: WildAreaData, b: WildAreaData) -> bool: return a.level_min < b.level_min
	)
	return areas
