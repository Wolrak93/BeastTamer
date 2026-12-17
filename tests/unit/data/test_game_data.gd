extends GutTest
## Every game data file under data/ must load and pass DataValidator.


func _load_all(dir_path: String) -> Array[Resource]:
	var resources: Array[Resource] = []
	for file in DirAccess.get_files_at(dir_path):
		if file.ends_with(".tres"):
			resources.append(load(dir_path.path_join(file)))
	return resources


func test_abilities_are_valid() -> void:
	var abilities := _load_all("res://data/abilities")
	assert_gt(abilities.size(), 0)
	for ability: AbilityData in abilities:
		assert_eq(DataValidator.validate_ability(ability), [] as Array[String], str(ability.id))


func test_ability_ids_are_unique_and_match_file_names() -> void:
	var seen := {}
	for file in DirAccess.get_files_at("res://data/abilities"):
		if not file.ends_with(".tres"):
			continue
		var ability: AbilityData = load("res://data/abilities".path_join(file))
		assert_eq(String(ability.id), file.get_basename())
		assert_false(seen.has(ability.id), "duplicate id %s" % ability.id)
		seen[ability.id] = true


func test_creature_types_are_valid() -> void:
	for creature_type: CreatureTypeData in _load_all("res://data/creature_types"):
		assert_eq(DataValidator.validate_creature_type(creature_type), [] as Array[String])


func test_stances_are_valid() -> void:
	for stance: StanceData in _load_all("res://data/stances"):
		assert_eq(DataValidator.validate_stance(stance), [] as Array[String])


func test_combat_config_is_valid() -> void:
	var config: CombatConfig = load("res://data/combat_config.tres")
	assert_eq(DataValidator.validate_combat_config(config), [] as Array[String])
