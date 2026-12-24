extends GutTest
## Tests for BreedingRules (Breeding spec §3.1–§3.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const P = BreedingRules.Problem
const F = Sex.Type.FEMALE
const M = Sex.Type.MALE
const N = Sex.Type.NONE


func _beast(id: int, sex: int, species: BeastSpeciesData = null) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.id = id
	beast.sex = sex
	beast.species = species if species != null else Fx.species()
	return beast


## A species with an own id whose only creature type is in [param group].
func _species_in(group: CreatureTypeData.BreedingGroup) -> BeastSpeciesData:
	var type := Fx.creature_type()
	type.breeding_group = group
	var species := Fx.species([type])
	species.id = StringName("species_%d" % group)
	return species


func test_female_and_male_of_one_species() -> void:
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, M)), P.NONE)
	assert_eq(BreedingRules.check(_beast(1, M), _beast(2, F)), P.NONE)


func test_the_same_beast_twice() -> void:
	var beast := _beast(1, N)
	assert_eq(BreedingRules.check(beast, beast), P.SAME_BEAST)


func test_a_parent_of_an_egg_is_bound() -> void:
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, M), [2]), P.BOUND)
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, M), [1]), P.BOUND)
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, M), [3]), P.NONE)


func test_different_species_need_a_common_group() -> void:
	var nature := _species_in(CreatureTypeData.BreedingGroup.NATURE)
	var dark := _species_in(CreatureTypeData.BreedingGroup.DARK)
	assert_eq(BreedingRules.check(_beast(1, F, nature), _beast(2, M, dark)), P.NO_COMMON_GROUP)


func test_the_same_sex_twice() -> void:
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, F)), P.SAME_SEX)
	assert_eq(BreedingRules.check(_beast(1, M), _beast(2, M)), P.SAME_SEX)


func test_genderless_beasts_fit_every_sex() -> void:
	for sex: int in [F, M, N]:
		assert_eq(BreedingRules.check(_beast(1, N), _beast(2, sex)), P.NONE)
		assert_eq(BreedingRules.check(_beast(1, sex), _beast(2, N)), P.NONE)


func test_the_first_failing_reason_is_returned() -> void:
	var nature := _species_in(CreatureTypeData.BreedingGroup.NATURE)
	var dark := _species_in(CreatureTypeData.BreedingGroup.DARK)
	assert_eq(BreedingRules.check(_beast(1, F, nature), _beast(2, F, dark), [1]), P.BOUND)
	assert_eq(BreedingRules.check(_beast(1, F, nature), _beast(2, F, dark)), P.NO_COMMON_GROUP)


func test_mother_of() -> void:
	# [sex of the first, sex of the second, whether the first is the mother]
	for row: Array in [
		[F, M, true],
		[M, F, false],
		[F, N, true],
		[N, F, false],
		[M, N, false],
		[N, M, true],
		[N, N, true]
	]:
		var first := _beast(1, row[0])
		var second := _beast(2, row[1])
		var expected := first if row[2] else second
		assert_same(BreedingRules.mother_of(first, second), expected, str(row))


func test_the_species_pairs_of_the_roster() -> void:
	var pairs := []
	var roster := Roster.load_species()
	for i in roster.size():
		for j in range(i + 1, roster.size()):
			var first := _beast(1, N if roster[i].genderless else F, roster[i])
			var second := _beast(2, N if roster[j].genderless else M, roster[j])
			if BreedingRules.check(first, second) == P.NONE:
				pairs.append("%s-%s" % [roster[i].id, roster[j].id])
	assert_eq(
		pairs,
		[
			"aschmotte-dornranke",
			"felsbrecher-funkenwerk",
			"funkenwerk-glutschwinge",
			"gezeitenschlund-glutschwinge",
		]
	)


func test_every_problem_has_a_text() -> void:
	assert_eq(BreedingRules.describe(P.NONE), "")
	assert_eq(BreedingRules.describe(P.BOUND), "Has an egg")
	for problem: int in [P.SAME_BEAST, P.NO_COMMON_GROUP, P.SAME_SEX]:
		assert_ne(BreedingRules.describe(problem), "")


## New game spec §5.6: who finds a partner of another species in the first area.
func test_the_partners_of_the_starters_in_the_first_area() -> void:
	var partners := {}
	for starter in Roster.load_species(Roster.STARTER_DIR):
		partners[starter.id] = []
		for early in Roster.load_species(Roster.EARLY_DIR):
			if BreedingRules.can_mix(starter, early):
				partners[starter.id].append(early.id)
	assert_eq(
		partners,
		{
			&"irrwisch": [&"glibber", &"hutpilz", &"streuner"],
			&"knisterklotz": [],
			&"wirrauge": [&"glibber"],
			&"zeterling": [],
			&"zweihornwespe": [&"hutpilz", &"streuner"],
		}
	)
