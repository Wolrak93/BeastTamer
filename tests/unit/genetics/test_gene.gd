extends GutTest
## Tests for Gene (Individual beasts spec §2, §3.1).


func test_holds_active_and_recessive_allele() -> void:
	var active := Allele.new(2.0)
	var recessive := Allele.new(6.0)
	var gene := Gene.new(active, recessive)
	assert_same(gene.active, active)
	assert_same(gene.recessive, recessive)


func test_missing_alleles_default_to_zero() -> void:
	var gene := Gene.new()
	assert_eq(gene.active.value, 0.0)
	assert_eq(gene.recessive.value, 0.0)


func test_a_broken_active_allele_becomes_the_recessive_one() -> void:
	var broken := Allele.new(5.0, true)
	var intact := Allele.new(1.0)
	var gene := Gene.new(broken, intact)
	assert_same(gene.active, intact)
	assert_same(gene.recessive, broken)


func test_a_broken_recessive_allele_stays_recessive() -> void:
	var intact := Allele.new(1.0)
	var broken := Allele.new(5.0, true)
	var gene := Gene.new(intact, broken)
	assert_same(gene.active, intact)
	assert_same(gene.recessive, broken)


func test_two_broken_alleles_stay_as_given() -> void:
	var first := Allele.new(1.0, true)
	var second := Allele.new(2.0, true)
	var gene := Gene.new(first, second)
	assert_same(gene.active, first)
	assert_same(gene.recessive, second)


func test_random_gene_has_two_intact_alleles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var gene := Gene.random(rng)
	assert_false(gene.active.broken)
	assert_false(gene.recessive.broken)
	assert_ne(gene.active.value, gene.recessive.value, "two independent draws")
