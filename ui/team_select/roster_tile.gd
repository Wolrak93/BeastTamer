class_name RosterTile
extends Button
## A tile of the team select roster: a species (live portrait, name, creature types), a
## collection beast (portrait, name, species, level) or a text entry (Random, Training Dummy).
## Unavailable tiles are disabled and dimmed. The collection screen's list uses it too.

const SIZE := Vector2(140, 120)
const PORTRAIT_SIZE := 72
## Dims the whole tile, portrait and labels included: the default theme's disabled look
## barely differs from the normal one and does not reach child labels.
const UNAVAILABLE_MODULATE := Color(1, 1, 1, 0.35)

## The species of this tile; null for a text entry.
var species: BeastSpeciesData
## The collection beast of this tile; null for a species or text tile.
var beast: BeastInstance

var _title: Label
var _detail: Label
var _note := ""


func setup_species(tile_species: BeastSpeciesData) -> void:
	_build_portrait_tile(tile_species, null)
	_title.text = tile_species.display_name
	_detail.text = type_names(tile_species.creature_types)


## A tile of the collection beast [param instance]: portrait, name, species and level.
func setup_beast(instance: BeastInstance) -> void:
	beast = instance
	_build_portrait_tile(instance.species, instance.genome)
	_title.text = instance.get_display_name()
	_detail.text = "%s · Level %d" % [instance.species.display_name, instance.level]


## A tile without species: [param title] and a small [param detail] line.
func setup_text(title: String, detail: String) -> void:
	_build()
	_title.text = title
	_detail.text = detail


## Adds [param line] below the detail line (e.g. the team mark of the collection screen).
func add_detail_line(line: String) -> void:
	_detail.text += "\n" + line


## Shows [param note] as the last line, in place of the previous note; "" removes it.
func set_note(note: String) -> void:
	if not _note.is_empty():
		_detail.text = _detail.text.trim_suffix("\n" + _note)
	_note = note
	if not note.is_empty():
		_detail.text += "\n" + note


## Whether the tile can be picked; an unavailable tile is disabled and dimmed.
func set_available(available: bool) -> void:
	disabled = not available
	modulate = Color.WHITE if available else UNAVAILABLE_MODULATE


func get_title() -> String:
	return _title.text


func get_detail() -> String:
	return _detail.text


## "Rock / Aquatic" for [param types] (CreatureTypeData).
static func type_names(types: Array) -> String:
	var names := PackedStringArray()
	for creature_type: CreatureTypeData in types:
		names.append(creature_type.display_name)
	return " / ".join(names)


## [param genome] gives the portrait its size and colour (null = like the species).
func _build_portrait_tile(tile_species: BeastSpeciesData, genome: Genome) -> void:
	species = tile_species
	var box := _build()
	var portrait := BeastPortrait.new()
	portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.setup(tile_species, true, BeastModel.appearance_of(genome))
	box.add_child(portrait)
	box.move_child(portrait, 0)


func _build() -> VBoxContainer:
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A Button does not lay out its children: long names are trimmed, details wrap.
	_title = _make_label(16)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.clip_text = true
	_detail = _make_label(12)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title)
	box.add_child(_detail)
	add_child(box)
	return box


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
