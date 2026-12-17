class_name HpBar3D
extends MeshInstance3D
## Thin HP bar floating above a beast: fill level only, no numbers.

const SHADER := preload("res://battle/beast_actor/hp_bar.gdshader")
## Quad size before the shader scales it to a constant on-screen size.
const SIZE := Vector2(0.75, 0.065)

static var _material: ShaderMaterial

## Filled fraction 0..1.
var fill: float = 1.0:
	set = set_fill


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = SIZE
	mesh = quad
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_fill(value: float) -> void:
	fill = clampf(value, 0.0, 1.0)
	set_instance_shader_parameter(&"fill", fill)


func set_color(color: Color) -> void:
	set_instance_shader_parameter(&"fill_color", color)
