extends GutTest
## BeastSerializer normalises loaded nicknames (Individual beasts spec §6.4).

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_a_loaded_nickname_is_trimmed_and_shortened() -> void:
	var species := Fx.species_with_pool(&"pooled", 6, 4)
	var stats := StatConfig.new()
	var xp := XpConfig.new()
	var rng := RandomNumberGenerator.new()
	var beast := BeastInstance.create(species, 5, rng, stats, xp)
	beast.id = 3
	var data := BeastSerializer.to_data(beast)
	data["nickname"] = "  Abcdefghijklmnopqrstu "
	var warnings: Array[String] = []
	var loaded := BeastSerializer.from_data(data, {&"pooled": species}, stats, xp, warnings)
	assert_eq(loaded.nickname, "Abcdefghijklmnop")
