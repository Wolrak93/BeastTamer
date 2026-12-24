class_name SealCatalog
extends RefCounted
## Every kind of seal stone: the SealData in data/seals, from the weakest to the strongest.

const SEALS_DIR := "res://data/seals"


static func load_seals(dir: String = SEALS_DIR) -> Array[SealData]:
	var seals: Array[SealData] = []
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			seals.append(load(path) as SealData)
	seals.sort_custom(func(a: SealData, b: SealData) -> bool: return a.max_level < b.max_level)
	return seals


## The weakest kind in [param seals] (sorted like [method load_seals]) that binds a beast of
## [param level]; null when none does.
static func weakest_for(seals: Array[SealData], level: int) -> SealData:
	for seal in seals:
		if seal.can_bind(level):
			return seal
	return null
