class_name FocusController
extends Node
## Applies the player's FocusMeter (design spec §4.1) to Engine.time_scale and feeds it
## real (unscaled) time. Restores normal speed when it leaves the tree.

signal active_changed(active: bool)

const COMBAT_CONFIG_PATH := "res://data/combat_config.tres"

var meter: FocusMeter


func _init(config: CombatConfig = null) -> void:
	meter = FocusMeter.new(config if config != null else load(COMBAT_CONFIG_PATH))
	meter.active_changed.connect(_on_meter_active_changed)
	# Keep draining/recharging while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS


## Switches slow motion on/off. Returns the new state (false if it could not start).
func toggle() -> bool:
	return meter.toggle()


## Ends slow motion if it is active (e.g. at the end of a battle).
func stop() -> void:
	if meter.is_active():
		meter.toggle()


## Advances the meter by [param real_delta] unscaled seconds.
func advance(real_delta: float) -> void:
	meter.tick(real_delta)


func _process(delta: float) -> void:
	# Process delta is scaled by Engine.time_scale; undo that to get real seconds.
	var scale := Engine.time_scale
	advance(delta / scale if scale > 0.0 else delta)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _on_meter_active_changed(active: bool) -> void:
	Engine.time_scale = meter.get_time_scale()
	active_changed.emit(active)
