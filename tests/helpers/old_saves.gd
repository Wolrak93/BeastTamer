extends RefCounted
## Saves as older versions wrote them. Use via:
## const OldSaves = preload("res://tests/helpers/old_saves.gd")


## [param data] (SaveSerializer.to_data) as schema version 1 wrote it: no sex, no ancestry and no
## appearance genes.
static func as_version_1(data: Dictionary) -> Dictionary:
	var old := data.duplicate(true)
	old["schema_version"] = 1
	for beast: Dictionary in old["beasts"]:
		for key in ["sex", "mother_id", "father_id", "grandparent_ids"]:
			beast.erase(key)
		for id in GeneGroups.appearance_groups():
			(beast["genome"] as Dictionary).erase(String(id))
	return old
