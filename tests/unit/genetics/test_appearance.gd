extends GutTest
## Tests for Appearance (Breeding spec §6).

const Genes = preload("res://tests/helpers/genes.gd")


func _look(size: int, colour: int) -> Appearance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var genome := Genome.random(rng)
	Genes.set_value(genome, GeneGroups.SIZE, size)
	Genes.set_value(genome, GeneGroups.COLOUR, colour)
	return Appearance.of(genome, GeneticsConfig.new())


func test_the_scale_is_linear_over_the_size_value() -> void:
	assert_almost_eq(_look(0, 0).size_scale, 0.85, 0.0001)
	assert_almost_eq(_look(31, 0).size_scale, 1.15, 0.0001)
	assert_almost_eq(_look(10, 0).size_scale, 0.85 + 0.3 * 10.0 / 31.0, 0.0001)


func test_the_special_colour_starts_at_the_threshold() -> void:
	assert_false(_look(0, 28).special_colour)
	assert_true(_look(0, 29).special_colour)
	assert_true(_look(0, 31).special_colour)


func test_defective_genes_count_nothing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var genome := Genome.random(rng)
	Genes.set_value(genome, GeneGroups.COLOUR, 31)
	var gene := genome.get_group(GeneGroups.COLOUR)[0]
	gene.active.broken = true
	gene.recessive.broken = true
	assert_false(Appearance.of(genome, GeneticsConfig.new()).special_colour)


func test_without_genes_a_beast_looks_like_its_species() -> void:
	for genome: Genome in [null, Genome.new()]:
		var look := Appearance.of(genome, GeneticsConfig.new())
		assert_eq(look.size_scale, 1.0)
		assert_false(look.special_colour)


func test_description() -> void:
	assert_eq(Appearance.new().describe(), "Size 100 %")
	assert_eq(_look(31, 29).describe(), "Size 115 % · Special colour")


func test_about_1_in_1200_random_beasts_is_special() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var config := GeneticsConfig.new()
	var layout := {GeneGroups.COLOUR: GeneGroups.APPEARANCE_GENES}
	var special := 0
	for i in 50000:
		if Appearance.of(Genome.random(rng, layout), config).special_colour:
			special += 1
	assert_between(special / 50000.0, 1.0 / 2200.0, 1.0 / 800.0)


func test_every_roster_species_has_a_special_colour() -> void:
	for species in Roster.load_species():
		var unchanged := (
			fposmod(species.special_hue_shift, 1.0) == 0.0
			and species.special_saturation == 1.0
			and species.special_brightness == 1.0
		)
		assert_false(unchanged, "%s looks the same in its special colour" % species.id)
