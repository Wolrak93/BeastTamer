class_name Perception
extends RefCounted
## Snapshot of what one beast knows at a decision tick. Built by the battle layer from the
## scene; consumed by pure logic (BeastBrain, TargetPriority). Positions are world space.


## A beast as seen in the snapshot.
class BeastView:
	extends RefCounted
	var state: BeastState
	var position: Vector3
	## Seconds until this beast's special wind-up resolves; 0 when it is not winding up.
	## A knockback that lands before then cancels the wind-up.
	var wind_up_left := 0.0

	func _init(beast_state: BeastState, world_position: Vector3) -> void:
		state = beast_state
		position = world_position


## A telegraphed attack area that will resolve soon: a circle, or a cone from [member center]
## towards [member direction] when [member angle_deg] < 360.
class ThreatView:
	extends RefCounted
	var id: int
	var center: Vector3
	var radius: float
	var time_left: float
	var source_team: int
	## The caster's StatBlock.dodge_reference: what a defender's Reflex is compared with.
	var source_dodge_reference: int
	var direction: Vector3
	var angle_deg: float

	func _init(
		threat_id: int,
		area_center: Vector3,
		area_radius: float,
		seconds_left: float,
		team: int,
		source_reference: int,
		cone_direction: Vector3 = Vector3.ZERO,
		cone_angle_deg: float = 360.0,
	) -> void:
		id = threat_id
		center = area_center
		radius = area_radius
		time_left = seconds_left
		source_team = team
		source_dodge_reference = source_reference
		direction = cone_direction
		angle_deg = cone_angle_deg

	func covers(point: Vector3) -> bool:
		if angle_deg >= 360.0:
			return AreaGeometry.in_circle(center, radius, point)
		return AreaGeometry.in_cone(center, direction, radius, angle_deg, point)


var me: BeastView
var allies: Array[BeastView] = []  # excludes me
var enemies: Array[BeastView] = []
var threats: Array[ThreatView] = []
var arena_half_size: float = 15.0


func distance_to(view: BeastView) -> float:
	return flat_distance(me.position, view.position)


func find(state: BeastState) -> BeastView:
	for view in enemies + allies:
		if view.state == state:
			return view
	return null


func nearest_living_enemy() -> BeastView:
	return _nearest_living(enemies)


func nearest_living_ally() -> BeastView:
	return _nearest_living(allies)


## Keeps a point inside the arena with [param margin] meters to the walls.
func clamp_to_arena(point: Vector3, margin: float = 1.0) -> Vector3:
	var limit := arena_half_size - margin
	return Vector3(clampf(point.x, -limit, limit), point.y, clampf(point.z, -limit, limit))


func _nearest_living(views: Array[BeastView]) -> BeastView:
	var best: BeastView = null
	var best_distance := INF
	for view in views:
		if not view.state.is_alive():
			continue
		var d := distance_to(view)
		if d < best_distance:
			best_distance = d
			best = view
	return best


## Distance on the ground plane (y ignored).
static func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
