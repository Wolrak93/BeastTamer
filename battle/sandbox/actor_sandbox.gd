extends Node3D
## Manual check scene for arena + actors (Cycle 1, item 3). Not part of the real battle flow.
##
## Spawns two teams of placeholder beasts that wander around. Left click on the floor sends
## the blue team (team 0) there. Replaced by the real battle scene in later items.

const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const TEAM_SIZE := 3
const WANDER_PAUSE_MIN := 1.0
const WANDER_PAUSE_MAX := 3.0
const MODEL_DIR := "res://assets/models/quaternius_ultimate_monsters/"
## [display name, creature type ids, model file, model scale] — temporary until the roster
## exists as data (TODO item 10).
const SANDBOX_BEASTS := [
	["Glutschwinge", ["dragon"], "Dragon_Evolved.gltf", 0.6],
	["Felsbrecher", ["rock"], "Tribal.gltf", 0.55],
	["Dornranke", ["plant"], "Cactoro.gltf", 0.5],
	["Aschmotte", ["insect", "undead"], "Ghost_Skull.gltf", 0.55],
	["Gezeitenschlund", ["aquatic"], "Fish.gltf", 0.5],
	["Funkenwerk", ["construct"], "Alpaking_Evolved.gltf", 0.55],
]

var _actors: Array[BeastActor] = []
var _pause_left: Dictionary = {}  # BeastActor -> seconds until next wander target
var _manual_control: Dictionary = {}  # BeastActor -> true while following a click order

@onready var _arena: Arena = $Arena
@onready var _camera_rig: ArenaCamera = $ArenaCamera


func _ready() -> void:
	_spawn_teams()


func _physics_process(delta: float) -> void:
	if not _arena.is_navigation_ready:
		return
	for actor in _actors:
		if actor.is_moving():
			continue
		if _manual_control.get(actor, false):
			_manual_control.erase(actor)
			_pause_left[actor] = 4.0  # stay a moment where the player sent it
			continue
		_pause_left[actor] = _pause_left.get(actor, 0.0) - delta
		if _pause_left[actor] <= 0.0:
			actor.move_to(_random_point())
			_pause_left[actor] = randf_range(WANDER_PAUSE_MIN, WANDER_PAUSE_MAX)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("debug_move_order"):
		return
	var point: Variant = _mouse_to_floor((event as InputEventMouse).position)
	if point == null:
		return
	var offset_index := 0
	for actor in _actors:
		if actor.state.team != 0:
			continue
		actor.move_to(point + Vector3(offset_index * 1.5, 0, 0))
		_manual_control[actor] = true
		offset_index += 1


func _spawn_teams() -> void:
	for team in 2:
		for i in TEAM_SIZE:
			var entry: Array = SANDBOX_BEASTS[team * TEAM_SIZE + i]
			var actor: BeastActor = ACTOR_SCENE.instantiate()
			actor.setup(_make_species(entry), team)
			_arena.add_child(actor)
			actor.global_position = _arena.get_spawn_position(team, i, TEAM_SIZE)
			actor.face_direction(_arena.get_spawn_facing(team))
			_actors.append(actor)


func _make_species(entry: Array) -> BeastSpeciesData:
	var species := BeastSpeciesData.new()
	species.display_name = entry[0]
	species.id = StringName(species.display_name.to_lower())
	for type_id: String in entry[1]:
		species.creature_types.append(
			load("res://data/creature_types/%s.tres" % type_id) as CreatureTypeData
		)
	species.model_scene = load(MODEL_DIR + entry[2])
	species.model_scale = entry[3]
	species.move_speed = randf_range(3.0, 5.0)
	return species


func _random_point() -> Vector3:
	var limit := _arena.half_size - 2.0
	return Vector3(randf_range(-limit, limit), 0.0, randf_range(-limit, limit))


## Intersects the mouse ray with the floor plane (y = 0). Returns null if it misses.
func _mouse_to_floor(screen_position: Vector2) -> Variant:
	var camera := _camera_rig.get_camera()
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	return Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
