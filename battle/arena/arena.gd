class_name Arena
extends Node3D
## Battle arena: square floor with low walls, runtime-baked navigation and a spawn layout
## that works for any team size (design spec §5.2: team size is never hard-coded).
##
## Floor and walls are generated from [member half_size] so the arena size lives in one place.

## Emitted once the baked navigation mesh is part of the navigation map and paths can be
## queried (the map syncs asynchronously, a few physics frames after baking).
signal navigation_ready

const LAYER_WORLD := 1

@export var half_size: float = 15.0
@export var wall_height: float = 1.5
@export var wall_thickness: float = 1.0
## Distance of each team's spawn line from the arena center.
@export var spawn_distance: float = 9.0
## Gap between beasts of the same team at spawn.
@export var spawn_spacing: float = 3.0
@export var floor_color: Color = Color(0.38, 0.47, 0.32)
@export var wall_color: Color = Color(0.46, 0.43, 0.39)

var is_navigation_ready := false

@onready var _nav_region: NavigationRegion3D = $NavigationRegion3D


func _ready() -> void:
	_build_geometry()
	NavigationServer3D.map_changed.connect(_on_navigation_map_changed)
	_nav_region.bake_navigation_mesh(false)


func _exit_tree() -> void:
	if NavigationServer3D.map_changed.is_connected(_on_navigation_map_changed):
		NavigationServer3D.map_changed.disconnect(_on_navigation_map_changed)


## World position for beast [param index] of [param count] in [param team].
## Even teams start on +Z, odd teams on -Z, spread along X and centered.
func get_spawn_position(team: int, index: int, count: int) -> Vector3:
	var side := 1.0 if team % 2 == 0 else -1.0
	var x := (index - (count - 1) / 2.0) * spawn_spacing
	return Vector3(x, 0.0, side * spawn_distance)


## Direction a team faces at battle start (towards the arena center).
func get_spawn_facing(team: int) -> Vector3:
	return Vector3.FORWARD if team % 2 == 0 else Vector3.BACK


func _on_navigation_map_changed(map: RID) -> void:
	if is_navigation_ready or not is_inside_tree() or map != get_world_3d().navigation_map:
		return
	# The map may sync before our region is included; only report ready once it is.
	var owner_rid := NavigationServer3D.map_get_closest_point_owner(map, Vector3.ZERO)
	if owner_rid != _nav_region.get_rid():
		return
	is_navigation_ready = true
	NavigationServer3D.map_changed.disconnect(_on_navigation_map_changed)
	navigation_ready.emit()


func _build_geometry() -> void:
	var size := half_size * 2.0
	# Floor: top surface at y = 0.
	_add_box("Floor", Vector3(size, 1.0, size), Vector3(0, -0.5, 0), floor_color)
	# Walls around the floor.
	var wall_y := wall_height / 2.0
	var offset := half_size + wall_thickness / 2.0
	var long_side := size + wall_thickness * 2.0
	_add_box(
		"WallNorth",
		Vector3(long_side, wall_height, wall_thickness),
		Vector3(0, wall_y, -offset),
		wall_color
	)
	_add_box(
		"WallSouth",
		Vector3(long_side, wall_height, wall_thickness),
		Vector3(0, wall_y, offset),
		wall_color
	)
	_add_box(
		"WallWest",
		Vector3(wall_thickness, wall_height, size),
		Vector3(-offset, wall_y, 0),
		wall_color
	)
	_add_box(
		"WallEast",
		Vector3(wall_thickness, wall_height, size),
		Vector3(offset, wall_y, 0),
		wall_color
	)


func _add_box(node_name: String, box_size: Vector3, center: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = LAYER_WORLD
	body.position = center

	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = box_size
	shape.shape = box_shape
	body.add_child(shape)

	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	mesh.material = material
	mesh_instance.mesh = mesh
	body.add_child(mesh_instance)

	_nav_region.add_child(body)
