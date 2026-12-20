class_name SlotCard
extends Button
## One team slot on the team select screen: empty, a species or a collection beast (portrait and
## name), Random, or a training dummy with a creature type picker. A white outline marks the
## selected slot.

signal dummy_type_picked(dummy_type: CreatureTypeData)

const SIZE := Vector2(240, 96)
const PORTRAIT_SIZE := 80
const BACKGROUND := Color(0.08, 0.09, 0.11, 0.85)
const SELECTED_BORDER := Color(1, 1, 1)
const BORDER_WIDTH := 2
const SELECTED_BORDER_WIDTH := 4
## Space between the card's edge and its content, clear of the thickest border.
const INSET := SELECTED_BORDER_WIDTH + 2

var _team_color: Color
var _look_right := false
var _types: Array[CreatureTypeData] = []
var _portrait_holder: Control
var _title: Label
var _detail: Label
var _type_picker: OptionButton
var _shown_species: BeastSpeciesData
var _selected := false


## [param look_right]: portraits face right (cards on the left screen edge).
## [param dummy_types]: the creature types a dummy in this slot can take.
func setup(team_color: Color, look_right: bool, dummy_types: Array[CreatureTypeData]) -> void:
	_team_color = team_color
	_look_right = look_right
	_types = dummy_types
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE
	# A Button does not lay out its children: inset the row by hand, clear of the border.
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, INSET)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_portrait_holder = Control.new()
	_portrait_holder.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	_portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait_holder)
	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = _make_label(17)
	_detail = _make_label(12)
	info.add_child(_title)
	info.add_child(_detail)
	_type_picker = OptionButton.new()
	for creature_type in _types:
		_type_picker.add_item(creature_type.display_name)
	_type_picker.item_selected.connect(_on_type_picked)
	info.add_child(_type_picker)
	row.add_child(info)
	add_child(row)
	_apply_style()


func show_member(member: TeamMember) -> void:
	_type_picker.visible = false
	if member == null:
		_show(null, "Empty", "click, then pick")
	elif member.random:
		_show(null, "Random", "drawn at battle start")
	elif member.species.training_dummy:
		_show(null, member.species.display_name, "")
		_type_picker.visible = true
		_type_picker.select(_types.find(member.dummy_type))
	elif member.beast != null:
		_show(
			member.species,
			member.get_display_name(),
			(
				"Level %d · %s"
				% [member.beast.level, RosterTile.type_names(member.species.creature_types)]
			)
		)
	else:
		_show(
			member.species,
			member.species.display_name,
			RosterTile.type_names(member.species.creature_types)
		)


func set_selected(selected: bool) -> void:
	_selected = selected
	_apply_style()


func is_selected() -> bool:
	return _selected


func get_title() -> String:
	return _title.text


func get_type_picker() -> OptionButton:
	return _type_picker


## Shows [param title] / [param detail] and the portrait of [param species] (none for
## null). The portrait is rebuilt only when the species changes.
func _show(species: BeastSpeciesData, title: String, detail: String) -> void:
	_title.text = title
	_detail.text = detail
	if species == _shown_species:
		return
	_shown_species = species
	# Hidden until the queued free: it may stay in the tree for the rest of the frame.
	for child: Control in _portrait_holder.get_children():
		child.visible = false
		child.queue_free()
	if species == null:
		return
	var portrait := BeastPortrait.new()
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.setup(species, _look_right)
	_portrait_holder.add_child(portrait)


func _on_type_picked(index: int) -> void:
	dummy_type_picked.emit(_types[index])


func _apply_style() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.border_color = SELECTED_BORDER if _selected else _team_color
	style.set_border_width_all(SELECTED_BORDER_WIDTH if _selected else BORDER_WIDTH)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	for state in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(state, style)


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
