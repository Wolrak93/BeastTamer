class_name PlayerCommander
extends Node
## The player's conductor input (design spec §4). Turns input into Commander orders for
## the player's team; never moves a beast directly.
##
## 1-4 / Tab / left click: select own beast · Q W E R: specials on the hovered enemy
## (else the beast's current target, else the nearest enemy) · right click: enemy = focus
## target, ground = move · hold middle mouse: stance menu · Shift: "Dodge now!"
## · Space: toggle Focus slow motion
##
## Marks the enemy the selected beast is attacking. Switched off ([member enabled]), e.g.
## during the countdown and after the battle, it ignores input and shows no markers.

signal selection_changed(actor: BeastActor)
signal special_rejected(slot: int)
signal dodge_rejected
signal focus_rejected

const SELECT_ACTIONS: Array[String] = [
	"select_beast_1", "select_beast_2", "select_beast_3", "select_beast_4"
]
const ABILITY_ACTIONS: Array[String] = ["ability_1", "ability_2", "ability_3", "ability_4"]
## Stance menu options, clockwise from the top.
const STANCE_IDS: Array[StringName] = [
	&"balanced", &"seek_melee", &"reckless", &"protect_partner", &"evasive", &"keep_distance"
]
## Ray length for hovering beasts under the cursor.
const PICK_DISTANCE := 200.0

var commander: Commander
## Off: input is ignored, the stance menu closes and hover / target markers are cleared.
var enabled := true:
	set(value):
		enabled = value
		if not value:
			_clear_markers()

var _controller: BeastAIController
var _camera: Camera3D
var _team := 0
var _selected: BeastActor
var _hovered: BeastActor
var _stances: Array[StanceData] = []
var _radial: RadialMenu
var _focus: FocusController
var _targeted: BeastActor


## [param camera] may be null (tests): then there is no mouse hover / ground picking.
func setup(controller: BeastAIController, camera: Camera3D, team: int = 0) -> void:
	_controller = controller
	_camera = camera
	_team = team
	commander = Commander.new(team, ControllerOrders.new(controller))
	for id in STANCE_IDS:
		_stances.append(load("res://data/stances/%s.tres" % id) as StanceData)
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_radial = RadialMenu.new()
	layer.add_child(_radial)
	_select_next_living(-1)


func get_selected() -> BeastActor:
	return _selected


func get_own_actors() -> Array[BeastActor]:
	var own: Array[BeastActor] = []
	for actor in _controller.get_actors():
		if actor.state.team == _team:
			own.append(actor)
	return own


func select(index: int) -> void:
	var own := get_own_actors()
	if index >= 0 and index < own.size():
		select_actor(own[index])


func select_actor(actor: BeastActor) -> void:
	if actor == null or actor.state.team != _team or not actor.state.is_alive():
		return
	if actor == _selected:
		return
	if _selected != null and is_instance_valid(_selected):
		_selected.set_selected(false)
	_selected = actor
	actor.set_selected(true)
	selection_changed.emit(actor)


func select_next() -> void:
	_select_next_living(get_own_actors().find(_selected))


func set_hovered_actor(actor: BeastActor) -> void:
	if actor == _hovered:
		return
	if _hovered != null and is_instance_valid(_hovered):
		_hovered.set_hovered(false)
	_hovered = actor
	if actor != null:
		actor.set_hovered(true)


## Special [param slot] of the selected beast. Emits special_rejected if not possible.
func use_special(slot: int) -> bool:
	var ok := false
	if _selected != null:
		var specials := _selected.state.species.specials
		if slot < specials.size():
			var target: BeastState = null
			if AbilityRules.needs_target(specials[slot]):
				target = _special_target()
			ok = commander.use_ability(_selected.state, slot, target)
	if not ok:
		special_rejected.emit(slot)
	return ok


## Right click: on an enemy = attack it first; otherwise move to [param ground_point].
func command_at(clicked: BeastActor, ground_point: Variant) -> void:
	if _selected == null:
		return
	if clicked != null and clicked.state.team != _team and clicked.state.is_alive():
		commander.focus_target(_selected.state, clicked.state)
	elif ground_point != null:
		commander.move_to(_selected.state, ground_point)


func set_stance(stance: StanceData) -> void:
	if _selected != null:
		commander.set_stance(_selected.state, stance)


func dodge_now() -> bool:
	return _selected != null and commander.dodge_now(_selected.state)


## The player's Focus slow motion (optional).
func set_focus(focus: FocusController) -> void:
	_focus = focus


## Toggles Focus. Returns whether it is now active; emits focus_rejected if it could not start.
func toggle_focus() -> bool:
	if _focus == null:
		return false
	var was_active := _focus.meter.is_active()
	var active := _focus.toggle()
	if not was_active and not active:
		focus_rejected.emit()
	return active


func _process(_delta: float) -> void:
	if _selected == null or not _selected.state.is_alive():
		_select_next_living(get_own_actors().find(_selected))
	if not enabled:
		return
	_update_target_marker()
	if _camera == null:
		return
	var mouse := _camera.get_viewport().get_mouse_position()
	if _radial.is_open():
		_radial.point_at(mouse)


func _physics_process(_delta: float) -> void:
	if enabled and _camera != null:
		set_hovered_actor(_pick_actor(_camera.get_viewport().get_mouse_position()))


func _unhandled_input(event: InputEvent) -> void:
	if enabled and _handle_input(event):
		get_viewport().set_input_as_handled()


func _handle_input(event: InputEvent) -> bool:
	return _handle_selection(event) or _handle_orders(event) or _handle_stance_menu(event)


func _handle_selection(event: InputEvent) -> bool:
	for i in SELECT_ACTIONS.size():
		if event.is_action_pressed(SELECT_ACTIONS[i]):
			select(i)
			return true
	if event.is_action_pressed("select_next_beast"):
		select_next()
		return true
	if event.is_action_pressed("select_click"):
		select_actor(_hovered)
		return true
	return false


func _handle_orders(event: InputEvent) -> bool:
	for i in ABILITY_ACTIONS.size():
		if event.is_action_pressed(ABILITY_ACTIONS[i]):
			use_special(i)
			return true
	if event.is_action_pressed("dodge_now"):
		if not dodge_now():
			dodge_rejected.emit()
		return true
	if event.is_action_pressed("focus_toggle"):
		toggle_focus()
		return true
	if event.is_action_pressed("command") and event is InputEventMouse:
		command_at(_hovered, _ground_point((event as InputEventMouse).position))
		return true
	return false


## Hold to open at the cursor, release on a stance to choose it.
func _handle_stance_menu(event: InputEvent) -> bool:
	if event.is_action_pressed("stance_menu") and _selected != null:
		var mouse := _camera.get_viewport().get_mouse_position() if _camera else Vector2.ZERO
		var names: Array[String] = []
		for stance in _stances:
			names.append(stance.display_name)
		_radial.open(mouse, names, _stances.find(_selected.state.stance))
		return true
	if event.is_action_released("stance_menu") and _radial.is_open():
		var choice := _radial.close()
		if choice >= 0:
			set_stance(_stances[choice])
		return true
	return false


## Red arrow over the living enemy the selected beast currently attacks.
func _update_target_marker() -> void:
	var target: BeastActor = null
	if _selected != null and _selected.state.current_target != null:
		target = _controller.actor_of(_selected.state.current_target)
	if target != null and not target.state.is_alive():
		target = null
	if target == _targeted:
		return
	if _targeted != null and is_instance_valid(_targeted):
		_targeted.set_targeted(false)
	_targeted = target
	if target != null:
		target.set_targeted(true)


func _clear_markers() -> void:
	set_hovered_actor(null)
	if _targeted != null and is_instance_valid(_targeted):
		_targeted.set_targeted(false)
	_targeted = null
	if _radial != null and _radial.is_open():
		_radial.close()


func _select_next_living(from_index: int) -> void:
	var own := get_own_actors()
	for step in own.size():
		var actor := own[(from_index + 1 + step) % own.size()]
		if actor.state.is_alive():
			select_actor(actor)
			return


func _special_target() -> BeastState:
	if _hovered != null and _hovered.state.team != _team and _hovered.state.is_alive():
		return _hovered.state
	var current := _selected.state.current_target
	if current != null and current.is_alive():
		return current
	var best: BeastState = null
	var best_distance := INF
	for actor in _controller.get_actors():
		if actor.state.team == _team or not actor.state.is_alive():
			continue
		var distance := actor.global_position.distance_to(_selected.global_position)
		if distance < best_distance:
			best_distance = distance
			best = actor.state
	return best


func _pick_actor(screen_position: Vector2) -> BeastActor:
	var from := _camera.project_ray_origin(screen_position)
	var to := from + _camera.project_ray_normal(screen_position) * PICK_DISTANCE
	var query := PhysicsRayQueryParameters3D.create(from, to, BeastActor.LAYER_BEASTS)
	var hit := _camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.collider as BeastActor if hit and hit.collider is BeastActor else null


## Mouse ray hitting the floor plane (y = 0), or null.
func _ground_point(screen_position: Vector2) -> Variant:
	if _camera == null:
		return null
	var origin := _camera.project_ray_origin(screen_position)
	var direction := _camera.project_ray_normal(screen_position)
	return Plane(Vector3.UP, 0.0).intersects_ray(origin, direction)
