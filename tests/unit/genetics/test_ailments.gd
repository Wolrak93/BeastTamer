extends GutTest
## Tests for Ailments (Breeding spec §5).


func test_every_stat_has_its_own_ailment() -> void:
	var names := {}
	for stat in Stat.all():
		assert_ne(Ailments.display_name(stat), "", Stat.display_name(stat))
		names[Ailments.display_name(stat)] = true
	assert_eq(names.size(), Stat.Type.size())
	assert_eq(Ailments.display_name(Stat.Type.HP), "Weak Heart")
	assert_eq(Ailments.display_name(Stat.Type.AGILITY), "Stiff Joints")


func test_describe_lists_the_ailments_with_their_cost() -> void:
	var defects: Array[int] = [1, 0, 0, 0, 3, 0, 0, 0, 0]
	assert_eq(
		Ailments.describe(defects, StatConfig.new()),
		["Weak Heart: HP −10 %", "Stiff Joints: Agility −30 %"] as Array[String]
	)


func test_a_healthy_beast_has_no_lines() -> void:
	var defects: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0, 0]
	assert_eq(Ailments.describe(defects, StatConfig.new()), [] as Array[String])
