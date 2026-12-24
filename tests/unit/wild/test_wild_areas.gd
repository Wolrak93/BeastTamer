extends GutTest
## Tests for WildAreaData, WildConfig and their data (Obtaining beasts spec §3).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _area(level_min: int, level_max: int, species: Array) -> WildAreaData:
	var area := WildAreaData.new()
	area.id = &"test"
	area.display_name = "Test"
	area.level_min = level_min
	area.level_max = level_max
	area.species.assign(species)
	return area


func _errors(area: WildAreaData) -> int:
	return DataValidator.validate_wild_area(area).size()


func test_the_six_areas() -> void:
	var expected := {
		&"sunny_meadow": [1, 20, [&"streuner", &"glibber", &"hutpilz", &"blitzling"]],
		&"misty_forest": [20, 40, [&"dornranke", &"aschmotte"]],
		&"tidal_coast": [30, 60, [&"gezeitenschlund", &"dornranke"]],
		&"old_quarry": [40, 90, [&"felsbrecher", &"funkenwerk"]],
		&"ember_peak": [80, 150, [&"glutschwinge", &"felsbrecher"]],
		&"silent_ruins": [130, 256, [&"aschmotte", &"funkenwerk", &"gezeitenschlund"]],
	}
	var areas := WildAreaCatalog.load_areas()
	assert_eq(areas.map(func(area: WildAreaData) -> StringName: return area.id), expected.keys())
	for area in areas:
		assert_eq(DataValidator.validate_wild_area(area), [] as Array[String])
		assert_eq([area.level_min, area.level_max, Fx.ids(area.species)], expected[area.id])


func test_bad_areas_are_rejected() -> void:
	var species := Fx.species()
	assert_eq(_errors(_area(1, 256, [species])), 0)
	assert_gt(_errors(_area(1, 10, [])), 0, "no species")
	assert_gt(_errors(_area(1, 10, [species, species])), 0, "twice the same")
	assert_gt(_errors(_area(1, 10, [Fx.dummy_species()])), 0, "a training dummy")
	assert_gt(_errors(_area(1, 10, [null])), 0, "an empty entry")
	assert_gt(_errors(_area(0, 10, [species])), 0)
	assert_gt(_errors(_area(1, 257, [species])), 0)
	assert_gt(_errors(_area(20, 10, [species])), 0, "upside down")


func test_the_live_config_is_valid() -> void:
	var config: WildConfig = load(WildConfig.PATH)
	assert_eq(DataValidator.validate_wild_config(config), [] as Array[String])
	assert_almost_eq(config.single_chance, 0.4, 0.0001)
	assert_eq([config.level_offset_min, config.level_offset_max], [-2, 1])
	assert_almost_eq(config.outnumbered_bonus, 0.1, 0.0001)


func test_bad_configs_are_rejected() -> void:
	for bad: Array in [
		["single_chance", 1.5], ["level_offset_min", 2], ["outnumbered_bonus", -0.1]
	]:
		var config := WildConfig.new()
		config.set(bad[0], bad[1])
		assert_eq(DataValidator.validate_wild_config(config).size(), 1, str(bad))
