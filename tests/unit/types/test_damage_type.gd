extends GutTest
## Tests for DamageType (design spec §2.1).


func test_there_are_exactly_twelve_damage_types() -> void:
	assert_eq(DamageType.Type.size(), 12)


func test_all_types_lists_every_type_once() -> void:
	var all := DamageType.all()
	assert_eq(all.size(), 12)
	for t in DamageType.Type.values():
		assert_has(all, t)


func test_display_name_is_human_readable() -> void:
	assert_eq(DamageType.display_name(DamageType.Type.SLASHING), "Slashing")
	assert_eq(DamageType.display_name(DamageType.Type.NECROTIC), "Necrotic")


func test_every_type_has_a_display_name() -> void:
	for t in DamageType.all():
		assert_ne(DamageType.display_name(t), "", "missing display name for %d" % t)
