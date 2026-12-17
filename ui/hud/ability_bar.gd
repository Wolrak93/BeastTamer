class_name AbilityBar
extends HBoxContainer
## The selected beast's specials (Q/W/E/R) and "Dodge now!" with their keys and cooldowns.

const ABILITY_ACTIONS: Array[String] = ["ability_1", "ability_2", "ability_3", "ability_4"]
const DEFAULT_KEYS: Array[String] = ["Q", "W", "E", "R"]
const DODGE_ACTION := "dodge_now"
const SLOT_SIZE := Vector2(104, 58)
const BACKGROUND := Color(0.08, 0.09, 0.11, 0.85)
const COOLING := Color(1, 1, 1, 0.45)
const FLASH_COLOR := Color(1.0, 0.35, 0.3)
const FLASH_TIME := 0.25

var _actor: BeastActor
var _slots: Array[Dictionary] = []  # {panel, content, name, cooldown, key}; dodge is last
var _special_count := 0


func _init() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param actor]'s abilities (null hides the bar).
func show_beast(actor: BeastActor) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_slots.clear()
	_actor = actor
	_special_count = 0
	if actor == null:
		return
	var specials := actor.state.species.specials
	_special_count = mini(specials.size(), ABILITY_ACTIONS.size())
	for i in _special_count:
		var ability := specials[i]
		_add_slot(_key_text(ABILITY_ACTIONS[i], DEFAULT_KEYS[i]), ability.display_name, ability.id)
	_add_slot(_key_text(DODGE_ACTION, "Shift"), "Dodge", BeastBrain.DODGE_NOW_COOLDOWN_KEY)
	_refresh()


func get_slot_count() -> int:
	return _slots.size()


func get_slot_name(slot: int) -> String:
	return (_slots[slot].name as Label).text


func get_slot_cooldown_text(slot: int) -> String:
	return (_slots[slot].cooldown as Label).text


## Brief red flash on special [param slot]: the order was not possible (cooldown, ...).
func flash(slot: int) -> void:
	if slot >= 0 and slot < _special_count:
		_flash_panel(_slots[slot].panel)


func flash_dodge() -> void:
	if not _slots.is_empty():
		_flash_panel(_slots[-1].panel)


func _flash_panel(panel: Control) -> void:
	panel.self_modulate = FLASH_COLOR
	create_tween().tween_property(panel, "self_modulate", Color.WHITE, FLASH_TIME)


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if _actor == null or not is_instance_valid(_actor):
		return
	for slot in _slots:
		var remaining: float = _actor.state.cooldowns.remaining(slot.key)
		var cooling := remaining > 0.0
		(slot.cooldown as Label).text = str(ceili(remaining)) if cooling else ""
		(slot.content as Control).modulate = COOLING if cooling else Color.WHITE


func _add_slot(key_text: String, ability_name: String, cooldown_key: StringName) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = SLOT_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 0)
	var key := _label(key_text, 13, HORIZONTAL_ALIGNMENT_LEFT)
	key.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	var name_label := _label(ability_name, 14, HORIZONTAL_ALIGNMENT_CENTER)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(key)
	content.add_child(name_label)

	var cooldown := _label("", 24, HORIZONTAL_ALIGNMENT_CENTER)
	cooldown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	panel.add_child(content)
	panel.add_child(cooldown)
	add_child(panel)
	(
		_slots
		. append(
			{
				"panel": panel,
				"content": content,
				"name": name_label,
				"cooldown": cooldown,
				"key": cooldown_key,
			}
		)
	)


func _label(text: String, font_size: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	return label


## Key bound to [param action] (follows rebinding), or [param fallback].
static func _key_text(action: String, fallback: String) -> String:
	if not InputMap.has_action(action):
		return fallback
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			var keycode := key_event.physical_keycode
			if keycode == KEY_NONE:
				keycode = key_event.keycode
			return OS.get_keycode_string(keycode)
	return fallback
