extends GutTest
## Tests for GeneGroups (Individual beasts spec §3.1).


func test_stat_group_ids() -> void:
	assert_eq(GeneGroups.stat_group(Stat.Type.HP), &"stat_hp")
	assert_eq(GeneGroups.stat_group(Stat.Type.STRENGTH), &"stat_strength")
	assert_eq(GeneGroups.stat_group(Stat.Type.REFLEX), &"stat_reflex")


func test_every_stat_has_its_own_group() -> void:
	var ids := {}
	for stat in Stat.all():
		ids[GeneGroups.stat_group(stat)] = true
	assert_eq(ids.size(), Stat.Type.size())


func test_layout_has_four_genes_per_group() -> void:
	var layout := GeneGroups.layout()
	assert_eq(layout.size(), Stat.Type.size() + 2, "nine stats, size and colour")
	for stat in Stat.all():
		assert_eq(layout[GeneGroups.stat_group(stat)], 4)
	assert_eq(layout[GeneGroups.SIZE], 4)
	assert_eq(layout[GeneGroups.COLOUR], 4)
	assert_eq(GeneGroups.STAT_GENES, 4)


func test_stat_group_ids_are_fixed() -> void:
	var expected: Array[StringName] = [
		&"stat_hp",
		&"stat_strength",
		&"stat_toughness",
		&"stat_precision",
		&"stat_agility",
		&"stat_willpower",
		&"stat_resolve",
		&"stat_speed",
		&"stat_reflex",
	]
	var actual: Array[StringName] = []
	for stat in Stat.all():
		actual.append(GeneGroups.stat_group(stat))
	assert_eq(actual, expected, "persisted in save files: never change an id")
