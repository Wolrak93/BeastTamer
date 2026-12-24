class_name BindDialog
extends Control
## Binds defeated wild beasts on top of the result screen (Obtaining beasts spec §6.2): one
## BindPanel per beast. Every binding is autosaved. Closed until [method open].

const INSET := 16
const COLUMN_GAP := 24
## Room kept free around the beasts for title, "Close" and the borders. Beasts that need more than
## the rest of the window scroll.
const RESERVED := Vector2(2 * INSET + 8, 150)

var _save: SaveData
var _seals: Array[SealData] = []
var _panels: Array[BindPanel] = []
var _scroll := ScrollContainer.new()
var _columns := HBoxContainer.new()
var _close := Button.new()


func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = HatchedDialog.DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = HatchedDialog.BACKGROUND
	style.set_corner_radius_all(8)
	style.set_content_margin_all(INSET)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Bind the beasts you defeated"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	_columns.add_theme_constant_override("separation", COLUMN_GAP)
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_columns)
	box.add_child(_scroll)
	_close.text = "Close (Esc)"
	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(close)
	box.add_child(_close)
	_columns.minimum_size_changed.connect(_fit)
	resized.connect(_fit)


## [param beasts]: the defeated wild beasts, which join the collection of [param save].
func setup(save: SaveData, beasts: Array[BeastInstance], stat_config: StatConfig) -> void:
	_save = save
	_seals = SealCatalog.load_seals()
	for beast in beasts:
		var panel := BindPanel.new()
		panel.setup(beast, stat_config)
		panel.bind_requested.connect(_on_bind_requested.bind(panel))
		_columns.add_child(panel)
		_panels.append(panel)
	_refresh()


func open() -> void:
	visible = true


func close() -> void:
	visible = false


func get_panels() -> Array[BindPanel]:
	return _panels


func get_close_button() -> Button:
	return _close


## Both beasts take from the same stones, so every panel changes with each binding.
func _refresh() -> void:
	for panel in _panels:
		panel.refresh(_seals, _save.inventory)


func _on_bind_requested(panel: BindPanel) -> void:
	var seal := panel.get_picked_seal()
	if seal == null or not _save.seal_beast(panel.beast, seal):
		return
	ActiveSave.persist(self, _save)
	_refresh()


## As large as the beasts need, but never larger than the window.
func _fit() -> void:
	var needed := _columns.get_combined_minimum_size()
	var available := (size - RESERVED).max(Vector2.ZERO)
	if needed.y > available.y:
		# Room for the scroll bar next to the last column.
		needed.x += _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	_scroll.custom_minimum_size = needed.min(available)
