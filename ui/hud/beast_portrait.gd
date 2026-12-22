class_name BeastPortrait
extends TextureRect
## Small live portrait of a beast: its model idling in a private 3D world, rendered into a
## texture. Shows the species' initial instead when there is no model.

const RENDER_SIZE := 128
const FOV_DEG := 30.0
## Sideways turn so the beast looks towards the screen centre.
const TURN_DEG := 30.0
## < 1 zooms in a bit closer than the model's bounding sphere.
const FRAMING := 0.8

var _initial := ""
var _has_model := false


## [param look_right]: true for portraits on the left screen edge. [param appearance]: the size and
## colour of an individual beast (null = like the species).
func setup(species: BeastSpeciesData, look_right: bool, appearance: Appearance = null) -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_initial = species.display_name.left(1).to_upper()
	if species.model_scene == null:
		_add_initial_label()
		return
	_has_model = true
	var viewport := SubViewport.new()
	viewport.size = Vector2i(RENDER_SIZE, RENDER_SIZE)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var model := BeastModel.create(species, appearance)
	viewport.add_child(model)
	_play_idle(model)
	# Framed at the species' standard size, so a large beast fills more of the picture.
	var bounds := MeshBounds.of(model)
	var standard := AABB(bounds.position * species.model_scale, bounds.size * species.model_scale)
	viewport.add_child(_make_camera(standard, look_right))
	viewport.add_child(_make_light())
	texture = viewport.get_texture()


func has_model() -> bool:
	return _has_model


func get_initial() -> String:
	return _initial


func _make_camera(bounds: AABB, look_right: bool) -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = FOV_DEG
	var center := bounds.get_center()
	var distance := bounds.size.length() * 0.5 * FRAMING / sin(deg_to_rad(FOV_DEG * 0.5))
	# Models face +Z. Looking from the right (+X) makes them face screen-left, so mirror it.
	var turn := deg_to_rad(-TURN_DEG if look_right else TURN_DEG)
	var direction := Vector3(sin(turn), 0.3, cos(turn)).normalized()
	var eye := center + direction * distance
	camera.transform = Transform3D(Basis.looking_at(center - eye), eye)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.WHITE
	environment.ambient_light_energy = 0.6
	camera.environment = environment
	return camera


func _make_light() -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 20, 0)
	return light


func _play_idle(model: Node) -> void:
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	var player := players[0] as AnimationPlayer
	var anim_name := BeastActor.pick_animation(player.get_animation_list(), BeastActor.ANIM_IDLE)
	if anim_name == "":
		return
	player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	player.play(anim_name)


func _add_initial_label() -> void:
	var label := Label.new()
	label.text = _initial
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 32)
	add_child(label)
