extends GutTest
## Tests for Stat (Combat model v2 spec §3.1).


func test_there_are_exactly_nine_stats_in_spec_order() -> void:
	assert_eq(Stat.Type.size(), 9)
	assert_eq(Stat.Type.HP, 0)
	assert_eq(Stat.Type.STRENGTH, 1)
	assert_eq(Stat.Type.TOUGHNESS, 2)
	assert_eq(Stat.Type.PRECISION, 3)
	assert_eq(Stat.Type.AGILITY, 4)
	assert_eq(Stat.Type.WILLPOWER, 5)
	assert_eq(Stat.Type.RESOLVE, 6)
	assert_eq(Stat.Type.SPEED, 7)
	assert_eq(Stat.Type.REFLEX, 8)


func test_all_lists_every_stat_once_in_order() -> void:
	assert_eq(Stat.all(), [0, 1, 2, 3, 4, 5, 6, 7, 8])


func test_display_names() -> void:
	assert_eq(Stat.display_name(Stat.Type.HP), "HP")
	assert_eq(Stat.display_name(Stat.Type.WILLPOWER), "Willpower")
	assert_eq(Stat.display_name(Stat.Type.REFLEX), "Reflex")


func test_every_stat_has_a_display_name() -> void:
	for stat in Stat.all():
		assert_ne(Stat.display_name(stat), "", "missing display name for %d" % stat)


func test_unknown_stat_has_no_display_name() -> void:
	assert_eq(Stat.display_name(99), "")
