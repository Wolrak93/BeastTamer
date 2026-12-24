class_name WildAreaCard
extends Button
## A wild area to pick (Obtaining beasts spec §6.1): name, levels, the portraits of its species and
## a warning when it is above the team. Bordered like a selected SlotCard while it is picked.

const SIZE := Vector2(200, 160)
const PORTRAIT_SIZE := 52
## From four species on the portraits shrink, so they stay inside the narrowest card.
const SMALL_PORTRAIT_SIZE := 44
const MANY_SPECIES := 4
const WARNING_COLOR := Color(1.0, 0.6, 0.35)
const WARNING := "Stronger than your team"

var area: WildAreaData

var _labels: Array[Label] = []
var _warning: Label


## [param team_level]: the own average level; 0 (no team) never warns.
func setup(shown_area: WildAreaData, team_level: int) -> void:
	area = shown_area
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = SIZE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override("normal", _make_style(false))
	for state in ["pressed", "hover_pressed"]:
		add_theme_stylebox_override(state, _make_style(true))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	box.add_child(_make_label(area.display_name, 18))
	box.add_child(_make_label("Level %d–%d" % [area.level_min, area.level_max], 14))
	var portraits := HBoxContainer.new()
	portraits.alignment = BoxContainer.ALIGNMENT_CENTER
	portraits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portraits.custom_minimum_size.y = PORTRAIT_SIZE
	var many := area.species.size() >= MANY_SPECIES
	var side := SMALL_PORTRAIT_SIZE if many else PORTRAIT_SIZE
	for species in area.species:
		var portrait := PortraitFrame.new()
		portrait.custom_minimum_size = Vector2.ONE * side
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		portrait.show_species(species, true)
		portraits.add_child(portrait)
	box.add_child(portraits)
	_warning = _make_label(WARNING, 13)
	_warning.add_theme_color_override("font_color", WARNING_COLOR)
	# Transparent rather than hidden, so every card has the same layout.
	_warning.modulate.a = 1.0 if team_level > 0 and team_level < area.level_min else 0.0
	box.add_child(_warning)


func is_warning_shown() -> bool:
	return _warning.modulate.a > 0.0


## The texts of the card, one line each, without the warning.
func get_text_shown() -> String:
	return "%s\n%s" % [_labels[0].text, _labels[1].text]


func _make_style(picked: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = SlotCard.BACKGROUND
	style.set_corner_radius_all(6)
	if picked:
		style.border_color = SlotCard.SELECTED_BORDER
		style.set_border_width_all(SlotCard.SELECTED_BORDER_WIDTH)
	return style


func _make_label(text_shown: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_shown
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_labels.append(label)
	return label
