class_name BeastDetailPanel
extends VBoxContainer
## The right side of the collection screen (Individual beasts spec §8.4): portrait, name, species,
## types, size and colour, level and XP bar, the nine stats (value, IV, training), the ailments, the
## focus and the banked points, and "Release". Shows data only: changes go out as signals and
## CollectionScreen applies them.

## The name field of [param beast] was confirmed (Enter or focus lost); [param text] is uncleaned.
signal name_confirmed(beast: BeastInstance, text: String)
## [param stat]: the Stat.Type picked as the new focus.
signal focus_changed(stat: int)
signal release_requested

const TEAM_NOTE := "In your team"
const EGG_NOTE := "Has an egg"
const PORTRAIT_SIZE := 128
## Colour of the ailments and of the values they weaken.
const AILMENT_COLOR := Color(1.0, 0.45, 0.4)

var _stat_config: StatConfig
var _xp_config: XpConfig
var _beast: BeastInstance
var _details := VBoxContainer.new()
var _portrait := PortraitFrame.new()
var _name := LineEdit.new()
var _species := Label.new()
var _appearance := Label.new()
var _parents := Label.new()
var _level := Label.new()
var _xp_bar := ProgressBar.new()
## Per Stat.Type: [value, IV, training] labels.
var _stat_labels: Array = []
var _ailments := Label.new()
var _focus := OptionButton.new()
var _banked := Label.new()
var _release := Button.new()
var _release_note := Label.new()


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", 8)
	_details.visible = false
	add_child(_details)
	_name.max_length = NicknameRules.MAX_LENGTH
	_name.text_submitted.connect(_on_name_submitted)
	_name.focus_exited.connect(func() -> void: _confirm_name(_name.text))
	_details.add_child(_build_header())
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = 1.0
	_xp_bar.step = 0.0
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size.y = 12
	_details.add_child(_xp_bar)
	_details.add_child(_build_stat_table())
	_ailments.add_theme_color_override("font_color", AILMENT_COLOR)
	_details.add_child(_ailments)
	_details.add_child(_build_focus_row())
	_details.add_child(_banked)
	var release_row := HBoxContainer.new()
	_release.text = "Release"
	_release.focus_mode = Control.FOCUS_NONE
	_release.pressed.connect(func() -> void: release_requested.emit())
	release_row.add_child(_release)
	release_row.add_child(_release_note)
	_details.add_child(release_row)


## The configs for the stat table, the XP bar and the "(full)" mark. Call before show_beast.
func setup(stat_config: StatConfig, xp_config: XpConfig) -> void:
	_stat_config = stat_config
	_xp_config = xp_config


## Shows [param beast]; [param in_team] and [param has_egg] (a parent of an egg) block "Release"
## (spec §8.4, Breeding spec §9.2); [param parents]: see Kinship.describe_parents.
func show_beast(
	beast: BeastInstance, in_team: bool, has_egg: bool = false, parents: String = ""
) -> void:
	assert(_stat_config != null and _xp_config != null, "Call setup first")
	_release_name_focus()
	_beast = beast
	_details.visible = true
	_portrait.show_beast(beast, true)
	_name.text = beast.nickname
	_name.placeholder_text = beast.species.display_name
	_species.text = (
		"%s · %s · %s"
		% [
			beast.species.display_name,
			RosterTile.type_names(beast.species.creature_types),
			Sex.display_name(beast.sex),
		]
	)
	_appearance.text = BeastModel.appearance_of(beast.genome).describe()
	_parents.text = parents
	_level.text = "Level %d" % beast.level
	_xp_bar.value = XpRules.level_progress(beast.xp, beast.level, _xp_config)
	var ivs := beast.get_ivs()
	var defects := beast.get_defects()
	var stats := StatBlock.compute(
		beast.species, beast.level, _stat_config, ivs, beast.training, defects
	)
	for stat in Stat.all():
		var labels: Array = _stat_labels[stat]
		(labels[0] as Label).text = str(stats.get_value(stat))
		_mark(labels[0] as Label, defects[stat] > 0)
		(labels[1] as Label).text = str(ivs[stat])
		(labels[2] as Label).text = str(beast.training[stat])
		var full := beast.training[stat] >= _stat_config.training_max
		_focus.set_item_text(stat, Stat.display_name(stat) + (" (full)" if full else ""))
	_ailments.text = "\n".join(Ailments.describe(defects, _stat_config))
	_ailments.visible = not _ailments.text.is_empty()
	_focus.select(beast.focus)
	_banked.text = "Banked points: %d" % beast.banked_points
	var notes := PackedStringArray()
	if in_team:
		notes.append(TEAM_NOTE)
	if has_egg:
		notes.append(EGG_NOTE)
	_release_note.text = " · ".join(notes)
	_release.disabled = not notes.is_empty()


## Shows nothing (no beast selected).
func clear() -> void:
	_release_name_focus()
	_beast = null
	_details.visible = false


func get_beast() -> BeastInstance:
	return _beast


func is_details_visible() -> bool:
	return _details.visible


func get_name_edit() -> LineEdit:
	return _name


func get_species_text() -> String:
	return _species.text


## The size and colour line, e.g. "Size 104 % · Special colour".
func get_appearance_text() -> String:
	return _appearance.text


## The line with the parents, see Kinship.describe_parents.
func get_parents_text() -> String:
	return _parents.text


func get_level_text() -> String:
	return _level.text


func get_xp_bar() -> ProgressBar:
	return _xp_bar


## The texts of [param stat]'s row: value, IV, training.
func get_stat_row(stat: int) -> PackedStringArray:
	var row := PackedStringArray()
	for label: Label in _stat_labels[stat]:
		row.append(label.text)
	return row


## One line per ailment; "" for a healthy beast.
func get_ailment_text() -> String:
	return _ailments.text


## Whether the value of [param stat] is marked as weakened by an ailment.
func is_stat_marked(stat: int) -> bool:
	return (_stat_labels[stat][0] as Label).has_theme_color_override("font_color")


func get_focus_picker() -> OptionButton:
	return _focus


func get_banked_text() -> String:
	return _banked.text


func get_release_button() -> Button:
	return _release


## Why the beast cannot be released; "" when it can.
func get_release_note() -> String:
	return _release_note.text


func _mark(label: Label, weakened: bool) -> void:
	if weakened:
		label.add_theme_color_override("font_color", AILMENT_COLOR)
	else:
		label.remove_theme_color_override("font_color")


## Portrait on the left; name, species, size and colour, and level on the right.
func _build_header() -> HBoxContainer:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	_portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	header.add_child(_portrait)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_child(_name)
	lines.add_child(_species)
	lines.add_child(_appearance)
	_parents.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.add_child(_parents)
	lines.add_child(_level)
	header.add_child(lines)
	return header


func _build_stat_table() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 24)
	for header in ["Stat", "Value", "IV", "Training"]:
		grid.add_child(_make_label(header))
	for stat in Stat.all():
		grid.add_child(_make_label(Stat.display_name(stat)))
		var labels := [_make_label(""), _make_label(""), _make_label("")]
		for label: Label in labels:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
		_stat_labels.append(labels)
	return grid


func _build_focus_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_child(_make_label("Focus"))
	# Item index = Stat.Type.
	for stat in Stat.all():
		_focus.add_item(Stat.display_name(stat))
	_focus.focus_mode = Control.FOCUS_NONE
	_focus.item_selected.connect(func(index: int) -> void: focus_changed.emit(index))
	row.add_child(_focus)
	return row


func _on_name_submitted(text: String) -> void:
	_confirm_name(text)
	# Leaving the field also emits name_confirmed; CollectionScreen ignores the unchanged repeat.
	_name.release_focus()


func _confirm_name(text: String) -> void:
	if _beast != null:
		name_confirmed.emit(_beast, text)


## Losing focus fires focus_exited while the field and [member _beast] still belong to the old
## beast, so a typed name is confirmed for the right beast before the view changes.
func _release_name_focus() -> void:
	if _name.has_focus():
		_name.release_focus()


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label
