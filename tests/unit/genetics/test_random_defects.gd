extends GutTest
## Tests for broken alleles in random genomes (Breeding spec §4.4).


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## [broken alleles, all alleles, genes with a broken active and an intact recessive allele]
func _count(genome: Genome) -> Array[int]:
	var broken := 0
	var total := 0
	var wrong_order := 0
	for id in genome.get_group_ids():
		for gene in genome.get_group(id):
			total += 2
			broken += int(gene.active.broken) + int(gene.recessive.broken)
			wrong_order += int(gene.active.broken and not gene.recessive.broken)
	return [broken, total, wrong_order]


func test_random_genomes_are_intact_by_default() -> void:
	assert_eq(_count(Genome.random(_rng(1)))[0], 0)


func test_a_chance_of_1_breaks_every_allele() -> void:
	var counts := _count(Genome.random(_rng(1), {}, 1.0))
	assert_eq(counts[0], counts[1])


func test_the_chance_sets_the_share_of_broken_alleles() -> void:
	var rng := _rng(77)
	var broken := 0
	var total := 0
	var wrong_order := 0
	for i in 100:
		var counts := _count(Genome.random(rng, {}, 0.05))
		broken += counts[0]
		total += counts[1]
		wrong_order += counts[2]
	assert_between(float(broken) / total, 0.04, 0.06, "share of broken alleles")
	assert_eq(wrong_order, 0, "a single broken allele is recessive")
