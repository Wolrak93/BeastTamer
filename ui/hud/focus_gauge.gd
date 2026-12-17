class_name FocusGauge
extends PanelContainer
## Shows the Focus slow-motion meter: fill, active state (bright) and whether it can start.

const ACTION := "focus_toggle"
const WIDTH := 260
const COLOR_READY := Color(0.35, 0.8, 1.0)
const COLOR_ACTIVE := Color(0.6, 0.95, 1.0)
const COLOR_UNAVAILABLE := Color(0.35, 0.45, 0.55)
const BACKGROUND := Color(0.08, 0.09, 0.11, 0.85)
const FLASH_COLOR := Color(1.0, 0.35, 0.3)
const FLASH_TIME := 0.25

var _meter: FocusMeter
var _label: Label
var _bar: ProgressBar
var _fill_style: StyleBoxFlat


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(6)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_label = Label.new()
	_label.text = "Focus (%s)" % AbilityBar.key_text(ACTION, "Space")
	_label.add_theme_font_size_override("font_size", 13)
	row.add_child(_label)

	_bar = ProgressBar.new()
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 10
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.6)
	back.set_corner_radius_all(3)
	_fill_style = StyleBoxFlat.new()
	_fill_style.bg_color = COLOR_READY
	_fill_style.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", _fill_style)
	row.add_child(_bar)


func show_meter(meter: FocusMeter) -> void:
	_meter = meter
	_refresh()


func get_fraction() -> float:
	return _bar.value


func is_shown_active() -> bool:
	return _meter != null and _meter.is_active()


func is_shown_unavailable() -> bool:
	return _meter != null and not _meter.is_active() and not _meter.can_start()


## Brief red flash: Focus could not be switched on.
func flash() -> void:
	self_modulate = FLASH_COLOR
	create_tween().set_ignore_time_scale().tween_property(
		self, "self_modulate", Color.WHITE, FLASH_TIME
	)


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if _meter == null:
		return
	_bar.value = _meter.get_fraction()
	if is_shown_active():
		_fill_style.bg_color = COLOR_ACTIVE
	elif is_shown_unavailable():
		_fill_style.bg_color = COLOR_UNAVAILABLE
	else:
		_fill_style.bg_color = COLOR_READY
