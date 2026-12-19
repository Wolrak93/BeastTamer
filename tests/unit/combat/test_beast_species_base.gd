extends GutTest
## Tests for the base values of BeastSpeciesData (Combat model v2 spec §3.2).


func test_base_values_default_to_average() -> void:
	var s := BeastSpeciesData.new()
	for stat in Stat.all():
		assert_eq(s.get_base(stat), 100, Stat.display_name(stat))


func test_get_base_returns_the_matching_field() -> void:
	var s := BeastSpeciesData.new()
	s.base_hp = 1
	s.base_strength = 2
	s.base_toughness = 3
	s.base_precision = 4
	s.base_agility = 5
	s.base_willpower = 6
	s.base_resolve = 7
	s.base_speed = 8
	s.base_reflex = 9
	var bases := []
	for stat in Stat.all():
		bases.append(s.get_base(stat))
	assert_eq(bases, [1, 2, 3, 4, 5, 6, 7, 8, 9])
