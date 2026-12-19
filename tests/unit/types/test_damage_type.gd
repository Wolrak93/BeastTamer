extends GutTest
## Tests for DamageType (design spec §2.1, Combat model v2 spec §6.1).


func test_there_are_exactly_thirteen_damage_types() -> void:
	assert_eq(DamageType.Type.size(), 13)


func test_all_types_lists_every_type_once() -> void:
	var all := DamageType.all()
	assert_eq(all.size(), 13)
	for t in DamageType.Type.values():
		assert_has(all, t)


func test_water_is_appended_at_the_end() -> void:
	# Stored as int in .tres files: the existing indices must not move (spec §6.1).
	assert_eq(DamageType.Type.PSYCHIC, 11)
	assert_eq(DamageType.Type.WATER, 12)


func test_display_name_is_human_readable() -> void:
	assert_eq(DamageType.display_name(DamageType.Type.SLASHING), "Slashing")
	assert_eq(DamageType.display_name(DamageType.Type.NECROTIC), "Necrotic")
	assert_eq(DamageType.display_name(DamageType.Type.WATER), "Water")


func test_every_type_has_a_display_name() -> void:
	for t in DamageType.all():
		assert_ne(DamageType.display_name(t), "", "missing display name for %d" % t)
