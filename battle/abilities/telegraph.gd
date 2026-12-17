class_name Telegraph
extends MeshInstance3D
## Ground indicator shown while an area attack winds up (circle or cone). Fills up from
## the center with progress; flashes briefly when the attack resolves, then frees itself.

const SHADER := preload("res://battle/abilities/telegraph.gdshader")
const HEIGHT := 0.05
const FLASH_TIME := 0.18

var _material: ShaderMaterial
var _flash_left := -1.0


## Circle of [param radius] at [param center], or a cone (angle < 360) from [param center]
## towards [param direction] with length [param radius].
static func create(
	center: Vector3,
	radius: float,
	color: Color,
	direction: Vector3 = Vector3.FORWARD,
	angle_deg: float = 360.0,
) -> Telegraph:
	var telegraph := Telegraph.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	telegraph.mesh = plane
	telegraph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	telegraph._material = ShaderMaterial.new()
	telegraph._material.shader = SHADER
	telegraph._material.set_shader_parameter(&"color", color)
	telegraph._material.set_shader_parameter(&"angle_deg", angle_deg)
	telegraph.material_override = telegraph._material
	var flat_dir := Vector3(direction.x, 0.0, direction.z)
	var basis := Basis.IDENTITY
	if flat_dir.length_squared() > 0.0001:
		basis = Basis.looking_at(flat_dir.normalized())
	telegraph.transform = Transform3D(basis, Vector3(center.x, HEIGHT, center.z))
	return telegraph


func set_progress(value: float) -> void:
	_material.set_shader_parameter(&"progress", clampf(value, 0.0, 1.0))


## Shows the resolution flash, then removes the indicator.
func resolve() -> void:
	set_progress(1.0)
	_flash_left = FLASH_TIME


func _process(delta: float) -> void:
	if _flash_left < 0.0:
		return
	_flash_left -= delta
	_material.set_shader_parameter(&"flash", clampf(_flash_left / FLASH_TIME, 0.0, 1.0))
	if _flash_left <= 0.0:
		queue_free()
