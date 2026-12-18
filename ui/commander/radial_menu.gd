class_name RadialMenu
extends Control
## Pie menu opened at the cursor: options are arranged clockwise starting at the top; the
## option in the cursor's direction is highlighted. Releasing in the center cancels.

const RADIUS := 120.0
const DEAD_ZONE := 28.0
const FONT_SIZE := 15
const BACKGROUND := Color(0.06, 0.07, 0.09, 0.82)
const HIGHLIGHT := Color(1.0, 0.85, 0.3, 0.35)
const DIVIDER := Color(1, 1, 1, 0.15)
const TEXT := Color(1, 1, 1)
const TEXT_CURRENT := Color(1.0, 0.85, 0.3)
const ARC_POINTS := 24

var _options: Array[String] = []
var _current := -1
var _highlighted := -1
var _center := Vector2.ZERO


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Index of the option in direction [param offset] from the center (-1 in the dead zone).
static func option_at(offset: Vector2, count: int) -> int:
	if count <= 0 or offset.length() < DEAD_ZONE:
		return -1
	var segment := 360.0 / count
	var angle := fposmod(rad_to_deg(atan2(offset.x, -offset.y)) + segment * 0.5, 360.0)
	return int(angle / segment) % count


## Shows the menu at [param center]; [param current] is marked as the active option.
func open(center: Vector2, options: Array[String], current: int) -> void:
	_options = options
	_current = current
	_center = center
	_highlighted = -1
	visible = true
	queue_redraw()


func point_at(mouse_position: Vector2) -> void:
	var option := option_at(mouse_position - _center, _options.size())
	if option != _highlighted:
		_highlighted = option
		queue_redraw()


func get_highlighted() -> int:
	return _highlighted


## Hides the menu and returns the chosen option (-1 = cancelled).
func close() -> int:
	visible = false
	return _highlighted


func is_open() -> bool:
	return visible


func _draw() -> void:
	var count := _options.size()
	if count == 0:
		return
	draw_circle(_center, RADIUS, BACKGROUND)
	var segment := TAU / count
	if _highlighted >= 0:
		draw_colored_polygon(_sector(_highlighted * segment - segment * 0.5, segment), HIGHLIGHT)
	var font := get_theme_default_font()
	for i in count:
		var edge := _direction(i * segment - segment * 0.5)
		draw_line(_center + edge * DEAD_ZONE, _center + edge * RADIUS, DIVIDER, 1.0)
		var text := _options[i]
		var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, FONT_SIZE)
		var anchor := _center + _direction(i * segment) * RADIUS * 0.66
		var color := TEXT_CURRENT if i == _current else TEXT
		draw_string(
			font,
			anchor + Vector2(-size.x * 0.5, size.y * 0.3),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			FONT_SIZE,
			color
		)
	draw_arc(_center, DEAD_ZONE, 0.0, TAU, ARC_POINTS, DIVIDER, 1.0)


## Clockwise from the top.
func _direction(angle: float) -> Vector2:
	return Vector2(sin(angle), -cos(angle))


func _sector(start: float, width: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in ARC_POINTS + 1:
		points.append(_center + _direction(start + width * i / ARC_POINTS) * RADIUS)
	for i in range(ARC_POINTS, -1, -1):
		points.append(_center + _direction(start + width * i / ARC_POINTS) * DEAD_ZONE)
	return points
