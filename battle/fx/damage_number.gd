class_name DamageNumber
extends Label3D
## Floating damage number that rises and fades. Color shows type effectiveness:
## orange = effective (> 1), white = neutral, grey = resisted (< 1), "Immune" at 0,
## light blue "Dodge" for evaded hits. Heals show a green "+N".

const LIFETIME := 0.9
const RISE := 1.2
const COLOR_EFFECTIVE := Color(1.0, 0.6, 0.15)
const COLOR_NEUTRAL := Color(1, 1, 1)
const COLOR_RESISTED := Color(0.65, 0.65, 0.7)
const COLOR_DODGE := Color(0.6, 0.9, 1.0)
const COLOR_HEAL := Color(0.4, 1.0, 0.45)
## Constant on-screen size: about 18 px (normal) / 22 px (effective) at the arena camera's FOV.
const PIXEL_SIZE := 0.0008
const FONT_SIZE := 32
const FONT_SIZE_EFFECTIVE := 40

var _age := 0.0
var _start_y := 0.0


## Creates a number for [param result] above [param world_position].
static func spawn(parent: Node, world_position: Vector3, result: DamageCalculator.Result) -> void:
	var number := _create()
	if result.evaded:
		number.text = "Dodge"
		number.modulate = COLOR_DODGE
	elif result.type_multiplier == 0.0:
		number.text = "Immune"
		number.modulate = COLOR_RESISTED
	else:
		number.text = str(result.amount)
		number.modulate = color_for(result.type_multiplier)
		if result.type_multiplier > 1.0:
			number.font_size = FONT_SIZE_EFFECTIVE
	_place(number, parent, world_position)


## Creates a green "+N" for [param amount] restored HP above [param world_position].
static func spawn_heal(parent: Node, world_position: Vector3, amount: int) -> void:
	var number := _create()
	number.text = "+%d" % amount
	number.modulate = COLOR_HEAL
	_place(number, parent, world_position)


static func _create() -> DamageNumber:
	var number := DamageNumber.new()
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number.no_depth_test = true
	number.fixed_size = true
	number.pixel_size = PIXEL_SIZE
	number.font_size = FONT_SIZE
	number.outline_size = 8
	return number


static func _place(number: DamageNumber, parent: Node, world_position: Vector3) -> void:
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
