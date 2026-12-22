extends GutTest
## Tests for BreedingLineStats: averages per generation over many breeding lines.

const Genes = preload("res://tests/helpers/genes.gd")
const LEVEL := 128

var _stats: BreedingLineStats
var _config: StatConfig


func before_each() -> void:
	_config = StatConfig.new()
	_stats = BreedingLineStats.new(_config, LEVEL)


## A beast whose nine IVs are all [param iv], without broken alleles.
func _beast(iv: int) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.genome = Genome.random(RandomNumberGenerator.new())
	for stat in Stat.all():
		Genes.set_value(beast.genome, GeneGroups.stat_group(stat), iv)
	return beast


func _line(genomes: Array) -> Array[Genome]:
	var line: Array[Genome] = []
	line.assign(genomes)
	return line


func test_averages_per_generation() -> void:
	_stats.record(_line([_beast(8).genome, _beast(20).genome]))
	_stats.record(_line([_beast(12).genome, _beast(24).genome]))
	assert_eq(_stats.get_generations(), 2)
	assert_almost_eq(_stats.get_iv(0), 10.0, 0.001)
	assert_almost_eq(_stats.get_iv(1), 22.0, 0.001)


func test_counts_defective_genes_and_ailments() -> void:
	var beast := _beast(16)
	Genes.make_defective(beast, Stat.Type.HP, 2)
	Genes.make_defective(beast, Stat.Type.SPEED, 1)
	_stats.record(_line([beast.genome]))
	assert_almost_eq(_stats.get_defective_genes(0), 3.0, 0.001)
	assert_almost_eq(_stats.get_ailments(0), 2.0, 0.001)
	assert_almost_eq(_stats.get_broken_share(0), 6.0 / 72.0, 0.001, "9 stats x 4 genes x 2")


func test_an_average_beast_has_full_strength() -> void:
	_stats.record(_line([_beast(_config.iv_placeholder).genome]))
	assert_almost_eq(_stats.get_strength(0), 1.0, 0.001)


func test_strength_rises_with_ivs_and_falls_with_ailments() -> void:
	_stats.record(_line([_beast(28).genome]))
	assert_gt(_stats.get_strength(0), 1.0)
	var weak := BreedingLineStats.new(_config, LEVEL)
	var beast := _beast(15)
	for stat in Stat.all():
		Genes.make_defective(beast, stat, 1)
	weak.record(_line([beast.genome]))
	assert_between(weak.get_strength(0), 0.85, 0.9, "every stat -10 % and a lower IV")


func test_report_has_one_row_per_wanted_generation() -> void:
	_stats.record(_line([_beast(8).genome, _beast(12).genome, _beast(20).genome]))
	var rows := _stats.report([0, 2, 9]).split("\n")
	assert_eq(rows.size(), 3, "header and two rows; generation 9 was not bred")
	assert_string_contains(rows[2], "20.0")


func test_wanted_iv_looks_at_the_wanted_stats_only() -> void:
	var beast := _beast(8)
	Genes.set_value(beast.genome, GeneGroups.stat_group(Stat.Type.SPEED), 28)
	_stats.record(_line([beast.genome]))
	assert_almost_eq(_stats.get_wanted_iv(0), _stats.get_iv(0), 0.001, "empty = all nine")
	var speed := BreedingLineStats.new(_config, LEVEL, [Stat.Type.SPEED])
	speed.record(_line([beast.genome]))
	assert_almost_eq(speed.get_wanted_iv(0), 28.0, 0.001)
