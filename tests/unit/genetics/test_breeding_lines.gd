extends GutTest
## Reproduces the defect rates of the Breeding spec §4.4 with the real genome code: defects meet in
## a line of siblings and stay hidden with fresh mates.

const LINES := 80
const GENERATIONS := 8


func _defective_stat_genes(genome: Genome) -> int:
	var count := 0
	for stat in Stat.all():
		count += genome.count_defective(GeneGroups.stat_group(stat))
	return count


## Average number of defective stat genes after GENERATIONS; [param siblings]: brother and sister
## breed in every generation, else each generation gets a new unrelated mate.
func _average_defects(siblings: bool) -> float:
	var config := GeneticsConfig.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var total := 0
	for line in LINES:
		var first := Genome.random(rng, {}, config.wild_broken_chance)
		var second := Genome.random(rng, {}, config.wild_broken_chance)
		for generation in GENERATIONS:
			var child := Inheritance.child_genome(first, second, config, rng)
			if siblings:
				second = Inheritance.child_genome(first, second, config, rng)
			else:
				second = Genome.random(rng, {}, config.wild_broken_chance)
			first = child
		total += _defective_stat_genes(first)
	return float(total) / LINES


func test_siblings_collect_defects() -> void:
	assert_between(_average_defects(true), 1.8, 3.6, "spec table: 2.7")


func test_fresh_mates_keep_defects_hidden() -> void:
	assert_lt(_average_defects(false), 0.5, "spec table: 0.2")
