extends GutTest
## Tests for Genome (Individual beasts spec §3.1–§3.3).


func _genes(active_values: Array, recessive_value: float = 0.0) -> Array[Gene]:
	var genes: Array[Gene] = []
	for value: float in active_values:
		genes.append(Gene.new(Allele.new(value), Allele.new(recessive_value)))
	return genes


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_iv_is_the_floored_sum_of_the_active_alleles() -> void:
	var genome := Genome.new()
	genome.set_group(GeneGroups.stat_group(Stat.Type.STRENGTH), _genes([1.5, 2.5, 3.5, 0.4]))
	assert_eq(genome.get_iv(Stat.Type.STRENGTH), 7)


func test_recessive_alleles_do_not_count() -> void:
	var genome := Genome.new()
	genome.set_group(GeneGroups.stat_group(Stat.Type.HP), _genes([1.0, 1.0, 1.0, 1.0], 7.0))
	assert_eq(genome.get_iv(Stat.Type.HP), 4)


func test_top_alleles_give_iv_31() -> void:
	var genome := Genome.new()
	genome.set_group(GeneGroups.stat_group(Stat.Type.SPEED), _genes([8.0, 8.0, 8.0, 8.0]))
	assert_eq(genome.get_iv(Stat.Type.SPEED), 31)


func test_missing_stat_group_gives_iv_0() -> void:
	assert_eq(Genome.new().get_iv(Stat.Type.REFLEX), 0)


func test_get_ivs_lists_every_stat_in_order() -> void:
	var genome := Genome.new()
	for stat in Stat.all():
		genome.set_group(GeneGroups.stat_group(stat), _genes([float(stat), 0.0, 0.0, 0.0]))
	assert_eq(genome.get_ivs(), [0, 1, 2, 3, 4, 5, 6, 7, 7] as Array[int], "8.0 is clamped")


func test_get_group_returns_a_copy() -> void:
	var genome := Genome.new()
	var id := GeneGroups.stat_group(Stat.Type.HP)
	genome.set_group(id, _genes([1.0, 1.0, 1.0, 1.0]))
	genome.get_group(id).clear()
	assert_eq(genome.get_group(id).size(), 4)


func test_set_group_keeps_its_own_array() -> void:
	var genome := Genome.new()
	var id := GeneGroups.stat_group(Stat.Type.HP)
	var genes := _genes([1.0, 1.0, 1.0, 1.0])
	genome.set_group(id, genes)
	genes.clear()
	assert_eq(genome.get_group(id).size(), 4)


func test_unknown_groups_are_kept() -> void:
	var genome := Genome.new()
	genome.set_group(&"colour_tone", _genes([2.0, 3.0]))
	assert_true(genome.has_group(&"colour_tone"))
	assert_eq(genome.get_group(&"colour_tone").size(), 2)
	assert_eq(genome.get_group_ids(), [&"colour_tone"] as Array[StringName])


func test_missing_group_is_empty() -> void:
	var genome := Genome.new()
	assert_false(genome.has_group(&"stat_hp"))
	assert_eq(genome.get_group(&"stat_hp").size(), 0)


func test_random_fills_the_full_layout() -> void:
	var genome := Genome.random(_rng(1))
	var layout := GeneGroups.layout()
	assert_eq(genome.get_group_ids().size(), layout.size())
	for id: StringName in layout:
		assert_eq(genome.get_group(id).size(), layout[id], String(id))


func test_random_takes_a_custom_layout() -> void:
	var genome := Genome.random(_rng(1), {&"size": 2})
	assert_eq(genome.get_group_ids(), [&"size"] as Array[StringName])
	assert_eq(genome.get_group(&"size").size(), 2)


func test_random_is_reproducible_with_the_same_seed() -> void:
	assert_eq(Genome.random(_rng(42)).get_ivs(), Genome.random(_rng(42)).get_ivs())


func test_random_ivs_form_a_bell_curve_around_15_5() -> void:
	var rng := _rng(12345)
	var total := 0
	var count := 0
	var middle := 0
	var out_of_range := 0
	for i in 400:
		for iv in Genome.random(rng).get_ivs():
			if iv < 0 or iv > 31:
				out_of_range += 1
			total += iv
			count += 1
			if iv >= 11 and iv <= 20:
				middle += 1
	var mean := float(total) / count
	var share := float(middle) / count
	assert_eq(out_of_range, 0, "IVs outside 0-31")
	assert_between(mean, 15.0, 16.0, "mean IV")
	assert_between(share, 0.55, 0.8, "share of IVs in 11-20")


func test_allele_range_and_gene_count_match_the_iv_range() -> void:
	assert_eq(int(Allele.MAX_VALUE) * GeneGroups.STAT_GENES, StatFormula.MAX_IV + 1)
