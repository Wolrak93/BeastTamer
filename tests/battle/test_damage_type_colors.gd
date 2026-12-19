extends GutTest
## Tests for DamageTypeColors: every damage type gets its own projectile colour.

const Fx = preload("res://tests/helpers/fixtures.gd")


func test_every_damage_type_has_a_color() -> void:
	for t in DamageType.all():
		assert_true(DamageTypeColors.COLORS.has(t), "no color for %s" % DamageType.display_name(t))


func test_damage_type_colors_are_distinct() -> void:
	var seen: Array[Color] = []
	for t in DamageType.all():
		var color: Color = DamageTypeColors.COLORS.get(t, Color.WHITE)
		assert_false(seen.has(color), "%s reuses a color" % DamageType.display_name(t))
		seen.append(color)


func test_an_ability_takes_the_color_of_its_first_damage_type() -> void:
	var ability := Fx.ability(&"strike", [DamageType.Type.FIRE, DamageType.Type.SLASHING])
	var fire: Color = DamageTypeColors.COLORS[DamageType.Type.FIRE]
	assert_eq(DamageTypeColors.for_ability(ability), fire)
