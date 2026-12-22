class_name DebugPanel
extends VBoxContainer
## The debug tools of the collection screen (Individual beasts spec §8.4), built only in debug
## builds: a generator (species and level, then "Create"), "Finish eggs", coins and the allele view
## of the selected beast (per group its genes, active / recessive, † = broken). Players never see
## alleles.

signal create_requested(species: BeastSpeciesData, level: int)
signal finish_eggs_requested
signal coins_requested

const BROKEN_MARK := "†"
## Coins per click on the coins button.
const COINS := 1000

var _species: Array[BeastSpeciesData] = []
var _species_picker := OptionButton.new()
var _level := SpinBox.new()
var _create := Button.new()
var _finish_eggs := Button.new()
var _coins := Button.new()
## Group id (StringName) -> Array of Labels, one per gene.
var _gene_labels := {}


func _init() -> void:
	add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "Debug"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)
	var generator := HBoxContainer.new()
	_species_picker.focus_mode = Control.FOCUS_NONE
	generator.add_child(_species_picker)
	_level.min_value = StatFormula.MIN_LEVEL
	_level.max_value = StatFormula.MAX_LEVEL
	_level.step = 1
	_level.prefix = "Level"
	# Enter applies the typed level; do not keep the focus in the field afterwards.
	_level.get_line_edit().text_submitted.connect(
		func(_text: String) -> void: _level.get_line_edit().release_focus()
	)
	generator.add_child(_level)
	_create.text = "Create"
	_create.focus_mode = Control.FOCUS_NONE
	_create.pressed.connect(_on_create)
	generator.add_child(_create)
	add_child(generator)
	_finish_eggs.text = "Finish eggs"
	_finish_eggs.tooltip_text = "Every egg can hatch at once"
	_finish_eggs.pressed.connect(func() -> void: finish_eggs_requested.emit())
	_coins.text = "+%d coins" % COINS
	_coins.pressed.connect(func() -> void: coins_requested.emit())
	var cheats := HBoxContainer.new()
	for button: Button in [_finish_eggs, _coins]:
		button.focus_mode = Control.FOCUS_NONE
		cheats.add_child(button)
	add_child(cheats)
	var legend := Label.new()
	legend.text = "Alleles: active / recessive, %s broken" % BROKEN_MARK
	add_child(legend)
	add_child(_build_gene_grid())


## "3.25 / 1.07": active / recessive value with two decimals; a broken allele gets a †.
static func format_gene(gene: Gene) -> String:
	return "%s / %s" % [_format_allele(gene.active), _format_allele(gene.recessive)]


static func _format_allele(allele: Allele) -> String:
	return "%.2f%s" % [allele.value, BROKEN_MARK if allele.broken else ""]


## [param roster]: the species the generator offers; training dummies are left out.
func setup(roster: Array[BeastSpeciesData]) -> void:
	_species.clear()
	_species_picker.clear()
	for species in roster:
		if species.training_dummy:
			continue
		_species.append(species)
		_species_picker.add_item(species.display_name)


## Shows every gene of [param beast].
func show_genome(beast: BeastInstance) -> void:
	for id: StringName in _gene_labels:
		var genes := beast.genome.get_group(id)
		var labels: Array = _gene_labels[id]
		for index in labels.size():
			var text := format_gene(genes[index]) if index < genes.size() else ""
			(labels[index] as Label).text = text


func clear_genome() -> void:
	for labels: Array in _gene_labels.values():
		for label: Label in labels:
			label.text = ""


func get_species_picker() -> OptionButton:
	return _species_picker


func get_level_picker() -> SpinBox:
	return _level


func get_create_button() -> Button:
	return _create


func get_finish_eggs_button() -> Button:
	return _finish_eggs


func get_coins_button() -> Button:
	return _coins


## The text of gene [param index] of [param stat]'s group.
func get_gene_text(stat: int, index: int) -> String:
	return get_group_gene_text(GeneGroups.stat_group(stat), index)


## The text of gene [param index] of group [param id].
func get_group_gene_text(id: StringName, index: int) -> String:
	return (_gene_labels[id][index] as Label).text


func _build_gene_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = GeneGroups.STAT_GENES + 1
	grid.add_theme_constant_override("h_separation", 16)
	for stat in Stat.all():
		_add_gene_row(grid, GeneGroups.stat_group(stat), Stat.display_name(stat))
	for id in GeneGroups.appearance_groups():
		_add_gene_row(grid, id, String(id).capitalize())
	return grid


func _add_gene_row(grid: GridContainer, id: StringName, title: String) -> void:
	var name_label := Label.new()
	name_label.text = title
	grid.add_child(name_label)
	var labels := []
	for index in GeneGroups.STAT_GENES:
		var label := Label.new()
		grid.add_child(label)
		labels.append(label)
	_gene_labels[id] = labels


func _on_create() -> void:
	# "Create" takes no focus, so a typed level would still be pending: apply it first.
	_level.apply()
	if _species.is_empty():
		return
	create_requested.emit(_species[_species_picker.selected], int(_level.value))
