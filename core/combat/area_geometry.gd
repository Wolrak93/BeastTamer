class_name AreaGeometry
extends RefCounted
## Hit-area tests on the ground plane (XZ). Heights are ignored.


static func in_circle(center: Vector3, radius: float, point: Vector3) -> bool:
	return _flat(point - center).length() <= radius


## Cone from [param origin] towards [param direction], [param length] long and
## [param angle_deg] wide in total (60 = 30 degrees to each side).
static func in_cone(
	origin: Vector3, direction: Vector3, length: float, angle_deg: float, point: Vector3
) -> bool:
	var offset := _flat(point - origin)
	var distance := offset.length()
	if distance > length:
		return false
	if distance < 0.0001:
		return true
	var forward := _flat(direction)
	if forward.length_squared() < 0.0001:
		return false
	return rad_to_deg(forward.angle_to(offset)) <= angle_deg * 0.5


## True if [param point] is within [param radius] of the segment [param a]-[param b].
static func near_segment(a: Vector3, b: Vector3, radius: float, point: Vector3) -> bool:
	var ab := _flat(b - a)
	var ap := _flat(point - a)
	var length_squared := ab.length_squared()
	var t := 0.0 if length_squared < 0.0001 else clampf(ap.dot(ab) / length_squared, 0.0, 1.0)
	return (ap - ab * t).length() <= radius


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
