extends GutTest
## Tests for DebugPanel, the generator and allele view of the collection screen (Individual
## beasts spec §8.4, debug builds only).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _panel: DebugPanel


func before_each() -> void:
	var roster: Array[BeastSpeciesData] = Roster.load_species()
	roster.append(load("res://data/dummy/training_dummy.tres") as BeastSpeciesData)
	_panel = DebugPanel.new()
	_panel.setup(roster)
	add_child_autofree(_panel)


func test_the_generator_offers_every_species_but_the_dummy() -> void:
	var picker := _panel.get_species_picker()
	assert_eq(picker.item_count, Roster.load_species().size())
	for index in picker.item_count:
		assert_ne(picker.get_item_text(index), "Training Dummy")
	assert_eq(int(_panel.get_level_picker().min_value), StatFormula.MIN_LEVEL)
	assert_eq(int(_panel.get_level_picker().max_value), StatFormula.MAX_LEVEL)


func test_create_emits_species_and_level() -> void:
	var picker := _panel.get_species_picker()
	var index := -1
	for i in picker.item_count:
		if picker.get_item_text(i) == "Felsbrecher":
			index = i
	assert_gt(index, -1, "Felsbrecher is in the roster")
	picker.select(index)
	_panel.get_level_picker().value = 30
	watch_signals(_panel)
	_panel.get_create_button().pressed.emit()
	var params: Array = get_signal_parameters(_panel, "create_requested")
	assert_eq((params[0] as BeastSpeciesData).id, &"felsbrecher")
	assert_eq(params[1], 30)


func test_create_uses_a_typed_level() -> void:
	_panel.get_species_picker().select(0)
	_panel.get_level_picker().get_line_edit().text = "42"
	watch_signals(_panel)
	_panel.get_create_button().pressed.emit()
	var params: Array = get_signal_parameters(_panel, "create_requested")
	assert_eq(params[1], 42)


func test_format_gene_marks_broken_alleles() -> void:
	assert_eq(DebugPanel.format_gene(Gene.new(Allele.new(3.254), Allele.new(1.0))), "3.25 / 1.00")
	var broken := Gene.new(Allele.new(3.25), Allele.new(1.0, true))
	assert_eq(DebugPanel.format_gene(broken), "3.25 / 1.00†")


func test_the_allele_view_shows_four_genes_per_stat() -> void:
	var beast: BeastInstance = Fx.save_of(["dornranke"], []).collection.find(1)
	_panel.show_genome(beast)
	for stat in Stat.all():
		var genes := beast.genome.get_group(GeneGroups.stat_group(stat))
		for index in GeneGroups.STAT_GENES:
			assert_eq(_panel.get_gene_text(stat, index), DebugPanel.format_gene(genes[index]))


func test_clear_empties_the_allele_view() -> void:
	var beast: BeastInstance = Fx.save_of(["dornranke"], []).collection.find(1)
	_panel.show_genome(beast)
	_panel.clear_genome()
	assert_eq(_panel.get_gene_text(Stat.Type.HP, 0), "")


func test_the_allele_view_shows_size_and_colour() -> void:
	var beast: BeastInstance = Fx.save_of(["dornranke"], []).collection.find(1)
	_panel.show_genome(beast)
	for id in GeneGroups.appearance_groups():
		var genes := beast.genome.get_group(id)
		for index in GeneGroups.APPEARANCE_GENES:
			assert_eq(_panel.get_group_gene_text(id, index), DebugPanel.format_gene(genes[index]))
	_panel.clear_genome()
	assert_eq(_panel.get_group_gene_text(GeneGroups.SIZE, 0), "")
