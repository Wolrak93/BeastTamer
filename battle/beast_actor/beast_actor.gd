class_name BeastActor
extends CharacterBody3D
## A beast in the 3D battle: wraps its BeastState (core) and handles movement, dashing,
## facing, model, animation and the HP bar. Decisions come from outside
## (BeastAIController / commanders), never from here.
##
## Call [method setup] before adding the actor to the tree.

signal arrived
signal died

const LAYER_WORLD := 1
const LAYER_BEASTS := 2
const TEAM_COLORS: Array[Color] = [Color(0.2, 0.55, 1.0), Color(1.0, 0.3, 0.25)]
const SELECTION_COLOR := Color(1, 1, 1)
const HOVER_COLOR := Color(1.0, 0.85, 0.2)
const TARGET_COLOR := Color(1.0, 0.2, 0.15)
## Meters between the HP bar and the target marker above it.
const TARGET_MARKER_GAP := 0.4
## Target arrow texture size (px) and its on-screen scale (about 20 px, like damage numbers).
const TARGET_ARROW_SIZE := 32
const TARGET_MARKER_PIXEL_SIZE := 0.0009
const TURN_SPEED := 10.0
## Horizontal distance at which a move target counts as reached. Must stay well below the
## shortest step the AI asks for, else short repositioning moves are skipped. Checked on the
## XZ plane because the baked navigation mesh sits slightly above the floor (voxel rounding).
const ARRIVE_DISTANCE := 0.1
const DASH_DURATION := 0.3
## Gap between the top of the model and the HP bar.
const HP_BAR_GAP := 0.3
## Spin speed of the taunt marker (radians per second).
const TAUNT_SPIN := 3.0
## Seconds the green glow stays after a heal.
const HEAL_FLASH_TIME := 0.5
## Animation names tried in order (case-insensitive; exact match first, then partial).
## Covers Quaternius rigs: ground monsters (Idle/Walk/Run), flyers (Flying_Idle/Fast_Flying).
const ANIM_IDLE: Array[String] = ["idle", "flying_idle"]
const ANIM_MOVE: Array[String] = ["walk", "fast_flying", "run"]
const ANIM_ATTACK: Array[String] = ["punch", "bite_front", "headbutt", "weapon"]
const ANIM_DEATH: Array[String] = ["death"]
## glTF models face +Z, Godot nodes face -Z: turn imported models around.
const MODEL_YAW_OFFSET := PI
const STAT_CONFIG_PATH := "res://data/stat_config.tres"

static var _arrow_texture: Texture2D

var state: BeastState
## The size and colour of the model (Breeding spec §6).
var appearance := Appearance.new()

var _has_target := false
var _target := Vector3.ZERO
var _face_point: Variant = null  # Vector3 to look at while not moving, or null
var _dash_velocity := Vector3.ZERO
var _dash_time_left := 0.0
var _dead := false
var _animation_player: AnimationPlayer
var _current_animation := ""
var _action_time_left := 0.0  # a one-shot animation (attack) is playing
var _hp_bar: HpBar3D
var _selection_ring: MeshInstance3D
var _hover_ring: MeshInstance3D
var _target_marker: Sprite3D
var _selected := false
var _hovered := false
var _targeted := false
var _status_fx: Dictionary = {}  # AbilityData.Effect -> Node3D
var _heal_flash_left := 0.0  # HEAL has no status; its fx shows while this timer runs

@onready var _nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var _model_root: Node3D = $Model
@onready var _team_ring: MeshInstance3D = $TeamRing


## [param stats] null = computed from the species' base values at StatConfig.default_level.
## [param look] null = like the species.
func setup(
	species: BeastSpeciesData, team: int, stats: StatBlock = null, look: Appearance = null
) -> void:
	if stats == null:
		var config := load(STAT_CONFIG_PATH) as StatConfig
		stats = StatBlock.compute(species, config.default_level, config)
	state = BeastState.new(species, team, stats)
	appearance = look if look != null else Appearance.new()


func _ready() -> void:
	assert(state != null, "BeastActor.setup() must be called before adding it to the tree")
	collision_layer = LAYER_BEASTS
	collision_mask = LAYER_WORLD | LAYER_BEASTS
	_build_model()
	_build_team_ring()
	_build_markers()
	_build_hp_bar()
	_build_status_fx()


func _physics_process(delta: float) -> void:
	state.tick(delta)
	_hp_bar.fill = state.hp / state.max_hp
	_update_status_fx(delta)
	if not state.is_alive():
		_handle_death()

	var move_velocity := _compute_move_velocity(delta)
	velocity.x = move_velocity.x
	velocity.z = move_velocity.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= ProjectSettings.get_setting("physics/3d/default_gravity", 9.8) * delta
	move_and_slide()

	if _dead:
		return
	var flat := Vector3(move_velocity.x, 0.0, move_velocity.z)
	if flat.length_squared() > 0.01:
		face_direction(flat, delta)
	elif _face_point != null:
		face_direction((_face_point as Vector3) - global_position, delta)
	_action_time_left -= delta
	if _action_time_left <= 0.0:
		_play_state_animation(ANIM_MOVE if flat.length_squared() > 0.01 else ANIM_IDLE)


## Walk to [param target] using navigation. Overrides any previous target.
func move_to(target: Vector3) -> void:
	_target = target
	_nav_agent.target_position = target
	_has_target = true


func stop() -> void:
	_has_target = false


func is_moving() -> bool:
	return _has_target


## Quick straight-line dash to [param point] (dodge, ability dash or knockback).
## Cancels the current move target.
## [param forced] (knockback) also moves an immobilized beast.
func dash_to(point: Vector3, forced: bool = false) -> void:
	if _dead or (state.is_immobilized() and not forced):
		return
	_has_target = false
	var offset := point - global_position
	offset.y = 0.0
	_dash_velocity = offset / DASH_DURATION
	_dash_time_left = DASH_DURATION


func is_dashing() -> bool:
	return _dash_time_left > 0.0


## Keep looking at [param point] while standing (null to stop).
func set_face_point(point: Variant) -> void:
	_face_point = point


## Plays the attack animation once (if the model has one).
func play_attack() -> void:
	_play_one_shot(ANIM_ATTACK)


func is_dead_visual() -> bool:
	return _dead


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


func _compute_move_velocity(delta: float) -> Vector3:
	if _dash_time_left > 0.0:
		_dash_time_left -= delta
		return _dash_velocity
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
	return direction.normalized() * state.stats.move_speed * state.get_move_speed_multiplier()


func _handle_death() -> void:
	if _dead:
		return
	_dead = true
	_has_target = false
	_dash_time_left = 0.0
	_face_point = null
	# Corpses no longer block other beasts.
	collision_layer = 0
	collision_mask = LAYER_WORLD
	_team_ring.visible = false
	_selection_ring.visible = false
	_hover_ring.visible = false
	_target_marker.visible = false
	_hp_bar.visible = false
	_play_one_shot(ANIM_DEATH)
	died.emit()


## Whether the visual for a status effect (or the short heal flash for HEAL) is shown.
func is_status_shown(effect: AbilityData.Effect) -> bool:
	return _status_fx.has(effect) and (_status_fx[effect] as Node3D).visible


## Shows a short green glow around the beast (a heal reached it).
func flash_heal() -> void:
	_heal_flash_left = HEAL_FLASH_TIME


func _update_status_fx(delta: float) -> void:
	_heal_flash_left = maxf(_heal_flash_left - delta, 0.0)
	for effect: AbilityData.Effect in _status_fx:
		var active := (
			_heal_flash_left > 0.0
			if effect == AbilityData.Effect.HEAL
			else state.has_status(effect)
		)
		(_status_fx[effect] as Node3D).visible = not _dead and active
	var taunt: Node3D = _status_fx[AbilityData.Effect.TAUNT]
	if taunt.visible:
		taunt.rotate_y(TAUNT_SPIN * delta)


## Simple shapes per status: shield bubble, buff ring, root ring, taunt marker, slow ring,
## weaken aura, and the green heal flash.
func _build_status_fx() -> void:
	var height := maxf(MeshBounds.of(_model_root).end.y, 1.0)
	var root := Node3D.new()
	root.name = "StatusFx"
	add_child(root)

	var bubble := SphereMesh.new()
	bubble.radius = maxf(height * 0.6, 0.9)
	bubble.height = bubble.radius * 2.0
	var shield := _make_fx(bubble, Color(0.4, 0.8, 1.0, 0.22), 0.3)
	shield.position.y = height * 0.5
	_add_fx(root, AbilityData.Effect.SHIELD, shield)

	var aura := TorusMesh.new()
	aura.inner_radius = 0.82
	aura.outer_radius = 0.92
	var buff := _make_fx(aura, Color(1.0, 0.55, 0.1, 0.9), 2.0)
	buff.position.y = 0.06
	_add_fx(root, AbilityData.Effect.BUFF, buff)

	var roots := TorusMesh.new()
	roots.inner_radius = 0.35
	roots.outer_radius = 0.7
	roots.rings = 6
	roots.ring_segments = 5
	var immobilize := _make_fx(roots, Color(0.35, 0.45, 0.15, 0.95), 0.0)
	immobilize.position.y = 0.12
	_add_fx(root, AbilityData.Effect.IMMOBILIZE, immobilize)

	var diamond := SphereMesh.new()
	diamond.radius = 0.14
	diamond.height = 0.4
	diamond.radial_segments = 4
	diamond.rings = 1
	var taunt := _make_fx(diamond, Color(1.0, 0.25, 0.7, 1.0), 1.5)
	taunt.position.y = _hp_bar.position.y + 0.4
	_add_fx(root, AbilityData.Effect.TAUNT, taunt)

	var frost := TorusMesh.new()
	frost.inner_radius = 0.55
	frost.outer_radius = 0.68
	var slow := _make_fx(frost, Color(0.45, 0.7, 1.0, 0.9), 1.2)
	slow.position.y = 0.1
	_add_fx(root, AbilityData.Effect.SLOW, slow)

	var haze := SphereMesh.new()
	haze.radius = maxf(height * 0.55, 0.85)
	haze.height = haze.radius * 2.0
	var weaken := _make_fx(haze, Color(0.6, 0.25, 0.9, 0.2), 0.6)
	weaken.position.y = height * 0.5
	_add_fx(root, AbilityData.Effect.WEAKEN, weaken)

	var glow := SphereMesh.new()
	glow.radius = maxf(height * 0.65, 0.95)
	glow.height = glow.radius * 2.0
	var heal := _make_fx(glow, Color(0.35, 1.0, 0.45, 0.3), 1.5)
	heal.position.y = height * 0.5
	_add_fx(root, AbilityData.Effect.HEAL, heal)


func _add_fx(root: Node3D, effect: AbilityData.Effect, node: Node3D) -> void:
	node.visible = false
	root.add_child(node)
	_status_fx[effect] = node


func _make_fx(mesh: PrimitiveMesh, color: Color, glow: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		material.emission_enabled = true
		material.emission = Color(color, 1.0)
		material.emission_energy_multiplier = glow
	mesh.material = material
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Thin HP bar just above the model's head (model heights differ a lot).
func _build_hp_bar() -> void:
	_hp_bar = HpBar3D.new()
	_hp_bar.name = "HpBar"
	_hp_bar.set_color(get_team_color())
	var model_top := MeshBounds.of(_model_root).end.y
	_hp_bar.position.y = model_top + HP_BAR_GAP
	add_child(_hp_bar)
	_build_target_marker(_hp_bar.position.y + TARGET_MARKER_GAP)


## Red arrow pointing down at the beast: constant size on screen, drawn on top of everything.
func _build_target_marker(height: float) -> void:
	var sprite := Sprite3D.new()
	sprite.name = "TargetMarker"
	sprite.texture = _target_arrow_texture()
	sprite.modulate = TARGET_COLOR
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.fixed_size = true
	sprite.pixel_size = TARGET_MARKER_PIXEL_SIZE
	sprite.no_depth_test = true
	sprite.render_priority = 1
	sprite.position.y = height
	sprite.visible = false
	add_child(sprite)
	_target_marker = sprite


## White downward triangle with a dark outline (tinted by the sprite), shared by all beasts.
static func _target_arrow_texture() -> Texture2D:
	if _arrow_texture != null:
		return _arrow_texture
	var image := Image.create(TARGET_ARROW_SIZE, TARGET_ARROW_SIZE, false, Image.FORMAT_RGBA8)
	var half := TARGET_ARROW_SIZE / 2.0
	for y in TARGET_ARROW_SIZE:
		# Row width shrinks from full (top) to zero (bottom).
		var row_half := half * (1.0 - float(y) / TARGET_ARROW_SIZE)
		for x in TARGET_ARROW_SIZE:
			var dx := absf(x + 0.5 - half)
			if dx <= row_half - 3.0 and y >= 3:
				image.set_pixel(x, y, Color.WHITE)
			elif dx <= row_half:
				image.set_pixel(x, y, Color(0, 0, 0, 0.9))
	_arrow_texture = ImageTexture.create_from_image(image)
	return _arrow_texture


func _build_model() -> void:
	if state.species.model_scene != null:
		var model := BeastModel.create(state.species, appearance)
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


## The beast the player currently commands (white ring).
func set_selected(value: bool) -> void:
	_selected = value
	_selection_ring.visible = value and not _dead


func is_selected() -> bool:
	return _selected


## The beast under the mouse cursor (yellow ring).
func set_hovered(value: bool) -> void:
	_hovered = value
	_hover_ring.visible = value and not _dead


func is_hovered() -> bool:
	return _hovered


## The enemy the player's selected beast is attacking (red arrow above it).
func set_targeted(value: bool) -> void:
	_targeted = value
	_target_marker.visible = value and not _dead


func is_targeted() -> bool:
	return _targeted


func _build_markers() -> void:
	_selection_ring = _make_ring("SelectionRing", 0.95, 1.08, SELECTION_COLOR)
	_hover_ring = _make_ring("HoverRing", 1.12, 1.2, HOVER_COLOR)


func _make_ring(node_name: String, inner: float, outer: float, color: Color) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = inner
	ring.outer_radius = outer
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material = material
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = ring
	node.position.y = 0.04
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


## Plays a looping state animation (idle / move) if the model has one.
func _play_state_animation(candidates: Array[String]) -> void:
	if _animation_player == null:
		return
	var anim_name := pick_animation(_animation_player.get_animation_list(), candidates)
	if anim_name == "" or anim_name == _current_animation:
		return
	# Imported glTF animations play once by default; state animations must loop.
	_animation_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_current_animation = anim_name
	_animation_player.play(anim_name, 0.2)


## Plays an animation once; state animations resume when it is over.
func _play_one_shot(candidates: Array[String]) -> void:
	if _animation_player == null:
		return
	var anim_name := pick_animation(_animation_player.get_animation_list(), candidates)
	if anim_name == "":
		return
	var animation := _animation_player.get_animation(anim_name)
	animation.loop_mode = Animation.LOOP_NONE
	_current_animation = anim_name
	_animation_player.play(anim_name, 0.1)
	_animation_player.seek(0.0, true)
	_action_time_left = animation.length
