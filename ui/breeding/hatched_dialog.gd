class_name HatchedDialog
extends Control
## Presents a newly hatched beast on top of the breeding screen (Breeding spec §9.1).

const DIM := Color(0.0, 0.0, 0.0, 0.7)
const BACKGROUND := Color(0.15, 0.16, 0.2)
const WIDTH := 460
const IVS_PER_ROW := 3
const INSET := 16

var _summary := BeastSummary.new()
var _close := Button.new()


func _init() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	# Opaque, unlike the default panel: the screen below must not shine through.
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, INSET)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = WIDTH
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	var title := Label.new()
	title.text = "A beast has hatched!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	_summary.set_ivs_per_row(IVS_PER_ROW)
	box.add_child(_summary)
	_close.text = "Continue (Esc)"
	_close.focus_mode = Control.FOCUS_NONE
	_close.pressed.connect(close)
	box.add_child(_close)


## Call before present.
func setup(stat_config: StatConfig) -> void:
	_summary.setup(stat_config)


func present(beast: BeastInstance) -> void:
	_summary.show_beast(beast)
	visible = true


func close() -> void:
	visible = false
	_summary.show_hint("")


func get_summary() -> BeastSummary:
	return _summary


func get_close_button() -> Button:
	return _close
