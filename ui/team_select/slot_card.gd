class_name SlotCard
extends Button
## One team slot on the team select screen: empty, a species or a collection beast (portrait and
## name), Random, or a training dummy with a creature type picker. A white outline marks the
## selected slot.

signal dummy_type_picked(dummy_type: CreatureTypeData)
## The player wants this slot empty.
signal clear_pressed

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
var _portrait_frame: PortraitFrame
var _title: Label
var _detail: Label
var _type_picker: OptionButton
var _clear := Button.new()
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
	_portrait_frame = PortraitFrame.new()
	_portrait_frame.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	row.add_child(_portrait_frame)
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
	_type_picker.fit_to_longest_item = false
	_type_picker.clip_text = true
	_clear.text = "×"
	_clear.flat = true
	_clear.tooltip_text = "Empty this slot"
	_clear.focus_mode = Control.FOCUS_NONE
	_clear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clear.pressed.connect(func() -> void: clear_pressed.emit())
	row.add_child(_clear)
	add_child(row)
	_apply_style()


func show_member(member: TeamMember) -> void:
	_clear.visible = member != null
	_type_picker.visible = false
	if member == null:
		_show(null, "Empty", "click, then pick")
	elif member.random:
		_show(null, "Random", "drawn at battle start")
	elif member.species.training_dummy:
		_show(null, member.species.display_name, "")
		_type_picker.visible = true
		_type_picker.select(_types.find(member.dummy_type))
	else:
		var detail := RosterTile.type_names(member.species.creature_types)
		if member.beast != null:
			detail = "Level %d · %s" % [member.get_level(), detail]
		_show(member, member.get_display_name(), detail)


func set_selected(selected: bool) -> void:
	_selected = selected
	_apply_style()


func is_selected() -> bool:
	return _selected


func get_title() -> String:
	return _title.text


func get_type_picker() -> OptionButton:
	return _type_picker


func get_clear_button() -> Button:
	return _clear


## Shows [param title] / [param detail] and the portrait of [param member] (none for null).
func _show(member: TeamMember, title: String, detail: String) -> void:
	_title.text = title
	_detail.text = detail
	if member == null:
		_portrait_frame.clear()
	elif member.beast != null:
		_portrait_frame.show_beast(member.beast, _look_right)
	else:
		_portrait_frame.show_species(member.species, _look_right)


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
