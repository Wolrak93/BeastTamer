class_name RosterTile
extends Button
## A tile of the team select roster: a species (live portrait, name, creature types) or a
## text entry (Random, Training Dummy). Disabled = greyed out.

const SIZE := Vector2(140, 120)
const PORTRAIT_SIZE := 72

## The species of this tile; null for a text entry.
var species: BeastSpeciesData

var _title: Label
var _detail: Label


func setup_species(beast: BeastSpeciesData) -> void:
	species = beast
	var box := _build()
	var portrait := BeastPortrait.new()
	portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.setup(beast, true)
	box.add_child(portrait)
	box.move_child(portrait, 0)
	_title.text = beast.display_name
	_detail.text = type_names(beast.creature_types)


## A tile without species: [param title] and a small [param detail] line.
func setup_text(title: String, detail: String) -> void:
	_build()
	_title.text = title
	_detail.text = detail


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


func _build() -> VBoxContainer:
	custom_minimum_size = SIZE
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = _make_label(16)
	_detail = _make_label(12)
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
