class_name DamageNumber
extends Label3D
## Floating damage number that rises and fades. Color shows type effectiveness:
## orange = effective (> 1), white = neutral, grey = resisted (< 1), "Immune" at 0.

const LIFETIME := 0.9
const RISE := 1.2
const COLOR_EFFECTIVE := Color(1.0, 0.6, 0.15)
const COLOR_NEUTRAL := Color(1, 1, 1)
const COLOR_RESISTED := Color(0.65, 0.65, 0.7)

var _age := 0.0
var _start_y := 0.0


## Creates a number for [param result] above [param world_position].
static func spawn(parent: Node, world_position: Vector3, result: DamageCalculator.Result) -> void:
	var number := DamageNumber.new()
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number.no_depth_test = true
	number.pixel_size = 0.012
	number.font_size = 56
	number.outline_size = 12
	if result.type_multiplier == 0.0:
		number.text = "Immune"
		number.modulate = COLOR_RESISTED
	else:
		number.text = str(result.amount)
		number.modulate = color_for(result.type_multiplier)
		if result.type_multiplier > 1.0:
			number.font_size = 72
	parent.add_child(number)
	number.global_position = world_position + Vector3(randf_range(-0.3, 0.3), 2.6, 0)
	number._start_y = number.position.y


static func color_for(type_multiplier: float) -> Color:
	if type_multiplier > 1.0:
		return COLOR_EFFECTIVE
	if type_multiplier < 1.0:
		return COLOR_RESISTED
	return COLOR_NEUTRAL


func _process(delta: float) -> void:
	_age += delta
	var t := _age / LIFETIME
	position.y = _start_y + RISE * t
	modulate.a = 1.0 - t * t
	if _age >= LIFETIME:
		queue_free()
