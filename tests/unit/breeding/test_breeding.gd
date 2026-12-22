extends GutTest
## Tests for Breeding.breed (Breeding spec §7).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")
const NOW := 5000

var _genetics: GeneticsConfig
var _mother: BeastInstance
var _father: BeastInstance


func before_each() -> void:
	_genetics = GeneticsConfig.new()
	var beasts := Fx.save_of(["glutschwinge", "gezeitenschlund"], [0, 0], 40).collection
	_mother = beasts.find(1)
	_father = beasts.find(2)
	_mother.sex = Sex.Type.FEMALE
	_father.sex = Sex.Type.MALE


func _breed(
	first: BeastInstance, second: BeastInstance, bound: Array[int] = [], seed_value: int = 1
) -> Egg:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return Breeding.breed(
		first, second, bound, NOW, rng, StatConfig.new(), XpConfig.new(), _genetics
	)


func test_a_pair_that_does_not_fit_lays_nothing() -> void:
	assert_null(_breed(_mother, _mother))
	assert_null(_breed(_mother, _father, [2]), "bound by another egg")
	_father.sex = Sex.Type.FEMALE
	assert_null(_breed(_mother, _father))


func test_the_child_is_a_new_beast_of_the_mothers_species() -> void:
	for egg: Egg in [_breed(_mother, _father), _breed(_father, _mother)]:
		var child := egg.child
		assert_eq(egg.laid_at, NOW)
		assert_eq(child.id, 0, "it gets its id when it hatches")
		assert_eq(child.species, _mother.species)
		assert_eq(child.level, 1)
		assert_eq(child.xp, 0)
		assert_eq(child.nickname, "")
		assert_eq(child.loadout, _mother.species.specials)
		assert_eq(child.training.max(), 0)
		assert_eq(child.banked_points, 0)
		assert_true(Sex.matches(child.sex, child.species))
		assert_eq(child.genome.get_group_ids().size(), GeneGroups.layout().size())


func test_the_child_knows_its_ancestors() -> void:
	_mother.mother_id = 11
	_mother.father_id = 12
	_father.mother_id = 13
	var child := _breed(_father, _mother).child
	assert_eq(child.mother_id, 1)
	assert_eq(child.father_id, 2)
	assert_eq(child.grandparent_ids, [11, 12, 13, 0] as Array[int])


func test_the_genes_come_from_the_parents() -> void:
	_genetics.mutation_chance = 0.0
	Genes.set_value(_mother.genome, GeneGroups.COLOUR, 24)
	Genes.set_value(_father.genome, GeneGroups.COLOUR, 12)
	for gene in _breed(_mother, _father).child.genome.get_group(GeneGroups.COLOUR):
		for allele: Allele in [gene.active, gene.recessive]:
			assert_has([0.0, 3.0, 6.0], allele.value)
			assert_false(allele.broken)


func test_both_genderless_the_first_is_the_mother() -> void:
	var beasts := Fx.save_of(["funkenwerk", "felsbrecher"], [0, 0]).collection
	var egg := _breed(beasts.find(2), beasts.find(1))
	assert_eq(egg.child.species.id, &"felsbrecher")
	assert_eq(egg.get_parent_ids(), [2, 1] as Array[int])


func test_children_are_female_or_male() -> void:
	var sexes := {}
	for seed_value in 30:
		sexes[_breed(_mother, _father, [], seed_value).child.sex] = true
	assert_eq(sexes.size(), 2)


func test_the_child_level_comes_from_the_config() -> void:
	_genetics.child_level = 10
	var child := _breed(_mother, _father).child
	assert_eq(child.level, 10)
	assert_eq(child.xp, XpRules.total_xp(10, XpConfig.new()))
	assert_eq(child.training[child.focus], TrainingRules.budget(10, StatConfig.new()))
