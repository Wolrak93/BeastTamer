class_name StarterScreen
extends Control
## The start of a new game (New game spec §3.2): the five starters in a circle on the left, the
## picked one on the right. "Start" creates the save, "Back (Esc)" leaves without one.

## Node path of the GameSession autoload (see BattleScene.SESSION_PATH).
const SESSION_PATH := "/root/GameSession"
const BACKGROUND := Color(0.1, 0.11, 0.14)
const MARGIN := 16
const TILE_SIZE := Vector2(158, 160)
const RADIUS := 175.0
const PORTRAIT_SIZE := 170
const INFO_WIDTH := 420
const PICKED_COLOR := Color.WHITE
## Border of the starters that lose to the picked one, and of those that beat it.
const LOSES_COLOR := Color(0.4, 0.8, 0.45)
const BEATS_COLOR := Color(1.0, 0.6, 0.35)
const HINT := "Pick your first beast."

var _circle: StarterCircle
var _picked: BeastSpeciesData
## Species id -> RosterTile.
var _tiles := {}
var _portrait := PortraitFrame.new()
var _info := Label.new()
var _name := LineEdit.new()
var _status := Label.new()
var _back := Button.new()
var _start := Button.new()


func _ready() -> void:
	_circle = load(StarterCircle.PATH) as StarterCircle
	_build()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()


## The picked starter; null at first.
func get_picked() -> BeastSpeciesData:
	return _picked


func get_tile(species_id: StringName) -> RosterTile:
	return _tiles.get(species_id)


func get_info_text() -> String:
	return _info.text


func get_name_field() -> LineEdit:
	return _name


func get_start_button() -> Button:
	return _start


func get_back_button() -> Button:
	return _back


## The message of a failed start; empty when there is none.
func get_status_text() -> String:
	return _status.text


func _session() -> Node:
	return get_node_or_null(SESSION_PATH)


func _build() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	var title := Label.new()
	title.text = "Choose your starter"
	title.add_theme_font_size_override("font_size", 24)
	page.add_child(title)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	columns.add_child(_build_circle())
	columns.add_child(_build_info())
	page.add_child(columns)
	var buttons := HBoxContainer.new()
	_back.text = "Back (Esc)"
	_back.pressed.connect(_on_back)
	_start.pressed.connect(_on_start)
	for button: Button in [_back, _start]:
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	page.add_child(buttons)


## The tiles on a circle, the first one at the top, clockwise.
func _build_circle() -> CenterContainer:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var area := Control.new()
	area.custom_minimum_size = Vector2.ONE * 2.0 * RADIUS + TILE_SIZE
	center.add_child(area)
	var count := _circle.species.size()
	var top := INF
	var bottom := -INF
	for i in count:
		var species := _circle.species[i]
		var tile := RosterTile.new()
		tile.setup_species(species)
		tile.custom_minimum_size = TILE_SIZE
		var place := Vector2.UP.rotated(TAU * i / count) * RADIUS
		tile.position = place + Vector2.ONE * RADIUS
		tile.size = TILE_SIZE
		tile.pressed.connect(_on_tile_pressed.bind(species))
		area.add_child(tile)
		_tiles[species.id] = tile
		top = minf(top, tile.position.y)
		bottom = maxf(bottom, tile.position.y + TILE_SIZE.y)
	# An odd circle is not as tall as it is wide: no empty strip at the bottom.
	area.custom_minimum_size.y = bottom - top
	return center


func _build_info() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = INFO_WIDTH
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	_portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_portrait)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_info)
	_name.placeholder_text = "Name (optional)"
	_name.max_length = NicknameRules.MAX_LENGTH
	column.add_child(_name)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", BEATS_COLOR)
	column.add_child(_status)
	return column


func _refresh() -> void:
	var session := _session()
	var has_slot: bool = session != null and session.new_game_slot > 0
	_start.disabled = _picked == null or not has_slot
	_start.text = "Start" if _picked == null else "Start with %s" % _picked.display_name
	_name.visible = _picked != null
	for tile: RosterTile in _tiles.values():
		_mark(tile, "", SlotCard.BACKGROUND)
	if _picked == null:
		_info.text = HINT
		return
	_portrait.show_species(_picked, true)
	var losers := _circle.beaten_by(_picked)
	var winners := _circle.winners_over(_picked)
	_mark(_tiles[_picked.id], "", PICKED_COLOR)
	for species in losers:
		_mark(_tiles[species.id], "Loses to %s" % _picked.display_name, LOSES_COLOR)
	for species in winners:
		_mark(_tiles[species.id], "Beats %s" % _picked.display_name, BEATS_COLOR)
	_info.text = (
		"%s · %s\n%s\n\nStrong against: %s\nWeak against: %s\n\nAbilities: %s"
		% [
			_picked.display_name,
			RosterTile.type_names(_picked.creature_types),
			_picked.description,
			_names(losers),
			_names(winners),
			_names(_picked.specials),
		]
	)


## Gives [param tile] a note and a border.
func _mark(tile: RosterTile, note: String, color: Color) -> void:
	tile.set_note(note)
	var style := StyleBoxFlat.new()
	style.bg_color = SlotCard.BACKGROUND
	style.set_corner_radius_all(6)
	style.border_color = color
	style.set_border_width_all(SlotCard.SELECTED_BORDER_WIDTH)
	for state in ["normal", "hover", "pressed"]:
		tile.add_theme_stylebox_override(state, style)


## "A, B" for [param items] with a display_name (species or abilities).
static func _names(items: Array) -> String:
	return ", ".join(items.map(func(item: Resource) -> String: return item.get("display_name")))


func _on_tile_pressed(species: BeastSpeciesData) -> void:
	_picked = species
	_status.text = ""
	_refresh()


func _on_start() -> void:
	var session := _session()
	if session == null or _picked == null:
		return
	if not session.new_game(session.new_game_slot, _picked, _name.text):
		_status.text = "The new game could not be saved."


func _on_back() -> void:
	var session := _session()
	if session != null:
		session.cancel_new_game()
