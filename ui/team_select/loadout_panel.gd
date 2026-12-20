class_name LoadoutPanel
extends PanelContainer
## The loadout of the selected beast on the team select screen: its ability pool as
## buttons. Equipped abilities are lit and show their key (Q W E R, in equip order). Own
## beasts toggle abilities by click; enemy beasts show their default loadout read-only.

signal ability_toggled(ability: AbilityData)
signal ability_hovered(ability: AbilityData)
signal reset_requested

const KEYS: Array[String] = ["Q", "W", "E", "R"]
const NO_KEY := "–"
## Flat enough that three rows (a pool of 7, Combat model v2 spec §5.3) fit the screen height.
const BUTTON_SIZE := Vector2(150, 44)
## Buttons per row: rows of 3 keep the panel narrow enough for the screen.
const COLUMNS := 3
const BACKGROUND := Color(0.06, 0.07, 0.09, 0.9)
const EQUIPPED_COLOR := Color(0.2, 0.45, 0.85)
const IDLE_COLOR := Color(0.16, 0.17, 0.2)
## How much lighter a clickable ability gets under the mouse and while pressed.
const HOVER_LIGHTEN := 0.15

var _title: Label
var _grid: GridContainer
var _reset: Button
var _buttons: Array[Button] = []


func _init() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	var header := HBoxContainer.new()
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 17)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_reset = Button.new()
	_reset.text = "Reset to default"
	_reset.pressed.connect(func() -> void: reset_requested.emit())
	header.add_child(_reset)
	box.add_child(header)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(_grid)
	add_child(box)


## Shows [param member] (null = empty slot). [param editable]: an own beast whose
## abilities can be toggled; otherwise its loadout is shown read-only.
func show_member(member: TeamMember, editable: bool) -> void:
	# Queued, not freed: a click rebuilds the panel while the clicked button still emits.
	# Hidden buttons stay in the tree until then, so they take no space and are no orphans.
	for button in _buttons:
		button.visible = false
		button.queue_free()
	_buttons.clear()
	_reset.visible = false
	if member == null:
		_title.text = "Pick a beast"
	elif member.random:
		_title.text = "Random beast: default loadout"
	elif member.species.training_dummy:
		_title.text = "Training dummy: no abilities"
	else:
		_show_pool(member, editable)


func get_ability_buttons() -> Array[Button]:
	return _buttons


func get_reset_button() -> Button:
	return _reset


func get_title() -> String:
	return _title.text


func _show_pool(member: TeamMember, editable: bool) -> void:
	var species := member.species
	var equipped := member.get_loadout()
	if editable:
		_title.text = (
			"%s: %d / %d abilities"
			% [member.get_display_name(), equipped.size(), BeastSpeciesData.MAX_SPECIALS]
		)
	else:
		_title.text = "%s: default loadout" % member.get_display_name()
	_reset.visible = editable
	var pool := species.ability_pool if not species.ability_pool.is_empty() else species.specials
	for ability in pool:
		var slot := equipped.find(ability)
		var key := KEYS[slot] if slot >= 0 else NO_KEY
		var button := _make_button(ability, key, slot >= 0, editable)
		if editable:
			button.pressed.connect(func() -> void: ability_toggled.emit(ability))
		button.mouse_entered.connect(func() -> void: ability_hovered.emit(ability))
		_grid.add_child(button)
		_buttons.append(button)


## [param editable] buttons light up under the mouse; read-only ones look the same in
## every state.
func _make_button(ability: AbilityData, key: String, equipped: bool, editable: bool) -> Button:
	var button := Button.new()
	# No focus: Enter or Space would press the last clicked ability again.
	button.focus_mode = Control.FOCUS_NONE
	button.text = "%s  %s" % [key, ability.display_name]
	button.custom_minimum_size = BUTTON_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = EQUIPPED_COLOR if equipped else IDLE_COLOR
	style.set_corner_radius_all(4)
	var lit := style
	if editable:
		lit = style.duplicate() as StyleBoxFlat
		lit.bg_color = style.bg_color.lightened(HOVER_LIGHTEN)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", lit)
	button.add_theme_stylebox_override("pressed", lit)
	return button
