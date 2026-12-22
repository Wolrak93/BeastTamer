extends GutTest
## Tests for BreedingLine: generations, selection and fresh mates (Breeding spec §10 item 6).

const LINES := 25
const GENERATIONS := 6

var _genetics: GeneticsConfig
var _rng: RandomNumberGenerator


func before_each() -> void:
	_genetics = GeneticsConfig.new()
	_rng = RandomNumberGenerator.new()
	_rng.seed = 2026


func _average_of_last(line: BreedingLine, value: Callable) -> float:
	var total := 0.0
	for i in LINES:
		total += value.call(line.run(GENERATIONS, _genetics, _rng).back())
	return total / LINES


func _iv_sum(genome: Genome) -> int:
	return BreedingLine.iv_sum(genome)


func _defects(genome: Genome) -> int:
	return genome.get_stat_defects().reduce(func(sum: int, n: int) -> int: return sum + n, 0)


func test_returns_the_founder_and_one_genome_per_generation() -> void:
	var genomes := BreedingLine.new().run(3, _genetics, _rng)
	assert_eq(genomes.size(), 4)
	for genome in genomes:
		assert_eq(genome.get_group_ids().size(), GeneGroups.layout().size())


func test_no_generations_gives_the_founder_only() -> void:
	assert_eq(BreedingLine.new().run(0, _genetics, _rng).size(), 1)


func test_iv_sum_adds_the_nine_stats_only() -> void:
	var genome := Genome.random(_rng)
	var total := 0
	for iv in genome.get_ivs():
		total += iv
	assert_eq(BreedingLine.iv_sum(genome), total)


func test_the_same_seed_gives_the_same_line() -> void:
	var first := BreedingLine.new(4).run(3, _genetics, _rng)
	_rng.seed = 2026
	var second := BreedingLine.new(4).run(3, _genetics, _rng)
	assert_eq(first.back().get_ivs(), second.back().get_ivs())


func test_selection_raises_the_ivs() -> void:
	var plain := _average_of_last(BreedingLine.new(2), _iv_sum)
	var selected := _average_of_last(BreedingLine.new(8), _iv_sum)
	assert_gt(selected, plain + 20.0)


func test_a_fresh_mate_now_and_then_keeps_defects_low() -> void:
	var siblings := _average_of_last(BreedingLine.new(2), _defects)
	var mixed := _average_of_last(BreedingLine.new(2, 3), _defects)
	assert_lt(mixed, siblings)


func test_without_mutation_and_defects_a_line_stays_healthy() -> void:
	_genetics.mutation_chance = 0.0
	_genetics.wild_broken_chance = 0.0
	assert_eq(_average_of_last(BreedingLine.new(2), _defects), 0.0)


func test_selection_by_two_stats_raises_these_more() -> void:
	var stats: Array[int] = [Stat.Type.STRENGTH, Stat.Type.SPEED]
	var by_two := BreedingLine.new(8)
	by_two.wanted = stats
	var two_ivs := func(genome: Genome) -> int: return BreedingLine.iv_sum(genome, stats)
	var by_all := _average_of_last(BreedingLine.new(8), two_ivs)
	assert_gt(_average_of_last(by_two, two_ivs), by_all + 6.0)
