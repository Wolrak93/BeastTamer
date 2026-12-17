class_name BeastActor
extends CharacterBody3D
## A beast in the 3D battle: wraps its BeastState (core) and handles movement, facing,
## model and animation. Decisions come from outside (AI intents / orders), never from here.
##
## Call [method setup] before adding the actor to the tree.

signal arrived

const LAYER_WORLD := 1
const LAYER_BEASTS := 2
const TEAM_COLORS: Array[Color] = [Color(0.2, 0.55, 1.0), Color(1.0, 0.3, 0.25)]
const TURN_SPEED := 10.0
## Horizontal distance at which a move target counts as reached. Checked on the XZ plane
## because the baked navigation mesh sits slightly above the floor (voxel rounding).
const ARRIVE_DISTANCE := 0.6
## Animation names tried in order (case-insensitive; exact match first, then partial).
## Covers Quaternius rigs: ground monsters (Idle/Walk/Run), flyers (Flying_Idle/Fast_Flying).
const ANIM_IDLE: Array[String] = ["idle", "flying_idle"]
const ANIM_MOVE: Array[String] = ["walk", "fast_flying", "run"]
## glTF models face +Z, Godot nodes face -Z: turn imported models around.
const MODEL_YAW_OFFSET := PI

var state: BeastState

var _has_target := false
var _target := Vector3.ZERO
var _animation_player: AnimationPlayer
var _current_animation := ""

@onready var _nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var _model_root: Node3D = $Model
@onready var _team_ring: MeshInstance3D = $TeamRing
@onready var _name_label: Label3D = $NameLabel


func setup(species: BeastSpeciesData, team: int) -> void:
	state = BeastState.new(species, team)


func _ready() -> void:
	assert(state != null, "BeastActor.setup() must be called before adding it to the tree")
	collision_layer = LAYER_BEASTS
	collision_mask = LAYER_WORLD | LAYER_BEASTS
	_build_model()
	_build_team_ring()
	_name_label.text = state.species.display_name


func _physics_process(delta: float) -> void:
	state.tick(delta)
	var move_velocity := _compute_move_velocity()
	velocity.x = move_velocity.x
	velocity.z = move_velocity.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= ProjectSettings.get_setting("physics/3d/default_gravity", 9.8) * delta
	move_and_slide()

	var flat := Vector3(move_velocity.x, 0.0, move_velocity.z)
	if flat.length_squared() > 0.01:
		face_direction(flat, delta)
		_play_animation(ANIM_MOVE)
	else:
		_play_animation(ANIM_IDLE)


## Walk to [param target] using navigation. Overrides any previous target.
func move_to(target: Vector3) -> void:
	_target = target
	_nav_agent.target_position = target
	_has_target = true


func stop() -> void:
	_has_target = false


func is_moving() -> bool:
	return _has_target


func get_team_color() -> Color:
	return TEAM_COLORS[state.team % TEAM_COLORS.size()]


## Turns smoothly towards [param direction] (y ignored). Pass delta = 0 to snap.
func face_direction(direction: Vector3, delta: float = 0.0) -> void:
	if Vector2(direction.x, direction.z).length_squared() < 0.0001:
		return
	var target_yaw := atan2(-direction.x, -direction.z)
	if delta <= 0.0:
		rotation.y = target_yaw
	else:
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(TURN_SPEED * delta, 0.0, 1.0))


func _compute_move_velocity() -> Vector3:
	if not _has_target:
		return Vector3.ZERO
	if not state.is_alive() or state.is_immobilized():
		return Vector3.ZERO
	var to_target := _target - global_position
	var reached := Vector2(to_target.x, to_target.z).length() <= ARRIVE_DISTANCE
	# A finished path short of the target means it is unreachable: stop there.
	if reached or _nav_agent.is_navigation_finished():
		_has_target = false
		arrived.emit()
		return Vector3.ZERO
	var direction := _nav_agent.get_next_path_position() - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return Vector3.ZERO
	return direction.normalized() * state.species.move_speed


func _build_model() -> void:
	if state.species.model_scene != null:
		var model := state.species.model_scene.instantiate() as Node3D
		model.scale = Vector3.ONE * state.species.model_scale
		model.rotation.y = MODEL_YAW_OFFSET
		_model_root.add_child(model)
		_animation_player = _find_animation_player(model)
	else:
		_model_root.add_child(_make_placeholder())


func _make_placeholder() -> Node3D:
	var root := Node3D.new()
	root.name = "Placeholder"
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.85, 0.82, 0.75)

	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.5
	capsule.height = 1.6
	capsule.material = material
	body.mesh = capsule
	body.position.y = 0.8
	root.add_child(body)

	# "Nose" marks the front (-Z) so facing is visible.
	var nose := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.3, 0.2, 0.4)
	box.material = material
	nose.mesh = box
	nose.position = Vector3(0, 1.2, -0.5)
	root.add_child(nose)
	return root


func _build_team_ring() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.65
	ring.outer_radius = 0.8
	var material := StandardMaterial3D.new()
	material.albedo_color = get_team_color()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material = material
	_team_ring.mesh = ring


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


## Picks the first available animation for [param candidates] (case-insensitive):
## an exact match for any candidate wins over partial matches ("Idle" before "Jump_Idle").
## Returns "" if nothing matches.
static func pick_animation(available: PackedStringArray, candidates: Array) -> String:
	for candidate: String in candidates:
		for anim_name in available:
			if anim_name.to_lower() == candidate.to_lower():
				return anim_name
	for candidate: String in candidates:
		for anim_name in available:
			if anim_name.to_lower().contains(candidate.to_lower()):
				return anim_name
	return ""


## Plays a looping state animation (idle / move) if the model has one.
func _play_animation(candidates: Array[String]) -> void:
	if _animation_player == null:
		return
	var anim_name := pick_animation(_animation_player.get_animation_list(), candidates)
	if anim_name == "" or anim_name == _current_animation:
		return
	# Imported glTF animations play once by default; state animations must loop.
	_animation_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_current_animation = anim_name
	_animation_player.play(anim_name, 0.2)
