extends GutTest
## Tests for GenomeSource: where the beasts of a balance run get their genomes from.

const Fx = preload("res://tests/helpers/fixtures.gd")
const LEVEL := 40

var _genetics: GeneticsConfig
var _rng: RandomNumberGenerator


func before_each() -> void:
	_genetics = GeneticsConfig.new()
	_rng = RandomNumberGenerator.new()
	_rng.seed = 7


func _beasts(source: GenomeSource, count: int) -> Array[BeastInstance]:
	var beasts: Array[BeastInstance] = []
	for i in count:
		beasts.append(
			source.create(Fx.species(), LEVEL, _rng, StatConfig.new(), XpConfig.new(), _genetics)
		)
	return beasts


func _has_defects(beast: BeastInstance) -> bool:
	return beast.get_defects().any(func(count: int) -> bool: return count > 0)


func test_random_beasts_never_have_ailments_but_wild_ones_can() -> void:
	_genetics.wild_broken_chance = 0.5
	assert_false(_beasts(GenomeSource.new(GenomeSource.RANDOM), 10).any(_has_defects))
	assert_true(_beasts(GenomeSource.new(GenomeSource.WILD), 10).any(_has_defects))


func test_bred_beasts_come_from_the_line() -> void:
	var source := GenomeSource.new(GenomeSource.BRED, BreedingLine.new(8), 5)
	var bred := 0
	for beast in _beasts(source, 10):
		bred += BreedingLine.iv_sum(beast.genome)
	var random := 0
	for beast in _beasts(GenomeSource.new(GenomeSource.RANDOM), 10):
		random += BreedingLine.iv_sum(beast.genome)
	assert_gt(bred, random + 200, "more than 20 IV points per beast")


func test_bred_beasts_have_level_training_and_sex() -> void:
	var source := GenomeSource.new(GenomeSource.BRED, BreedingLine.new(2), 1)
	var beast := _beasts(source, 1)[0]
	assert_eq(beast.level, LEVEL)
	assert_true(beast.training.any(func(points: int) -> bool: return points > 0))
	assert_true(Sex.matches(beast.sex, beast.species))


func test_known_kinds() -> void:
	assert_true(GenomeSource.is_known("bred"))
	assert_false(GenomeSource.is_known("cloned"))


func test_the_keeper_selects_by_the_highest_base_stats() -> void:
	var source := GenomeSource.new(GenomeSource.BRED, BreedingLine.new(2), 1)
	source.wanted_stats = 2
	_beasts(source, 1)
	assert_eq(source.line.wanted, TrainingRules.focus_order(Fx.species()).slice(0, 2))


func test_perfect_beasts_have_the_highest_ivs_and_no_ailment() -> void:
	var beast := _beasts(GenomeSource.new(GenomeSource.PERFECT), 1)[0]
	assert_eq(beast.get_ivs().min(), StatFormula.MAX_IV)
	assert_false(_has_defects(beast))
