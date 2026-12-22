class_name WildScreen
extends Control
## The wild areas (Obtaining beasts spec §6.1): pick an area on the left; the own team, the seal
## stones and the coins on the right. "Explore" starts a battle against wild beasts, "Mage" sells
## seals, "Back (Esc)" returns to the team select, where the team is changed.

const BACKGROUND := Color(0.1, 0.11, 0.14)
const MARGIN := 16
const AREA_COLUMNS := 3
const TEAM_COLUMNS := 2
const SIDE_WIDTH := 290

var _save: SaveData
var _areas: Array[WildAreaData] = []
var _own: Array[BeastInstance] = []
var _picked: WildAreaData
## WildAreaData id -> WildAreaCard.
var _cards := {}
var _team := GridContainer.new()
var _goods := Label.new()
var _problem := Label.new()
var _mage := Button.new()
var _back := Button.new()
var _explore := Button.new()


func _ready() -> void:
	_save = ActiveSave.of(
		self,
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig,
		load(GeneticsConfig.PATH) as GeneticsConfig
	)
	_areas = WildAreaCatalog.load_areas()
	_own = CollectionTeam.present_beasts(_save)
	_build()
	_show_picked(_first_area())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()


func get_card(area_id: StringName) -> WildAreaCard:
	return _cards[area_id]


func get_picked_area() -> WildAreaData:
	return _picked


func get_team_names() -> Array:
	return _team.get_children().map(func(tile: RosterTile) -> String: return tile.get_title())


## The coins and seals, one line each.
func get_goods_text() -> String:
	return _goods.text


func get_problem_text() -> String:
	return _problem.text


func get_mage_button() -> Button:
	return _mage


func get_back_button() -> Button:
	return _back


func get_explore_button() -> Button:
	return _explore


## The area picked last, else the strongest one whose range has begun at the team's level.
func _first_area() -> WildAreaData:
	var session := _session()
	if session != null and session.wild_area != null:
		return session.wild_area
	var level := CollectionTeam.average_level_of(_own)
	var first := _areas[0]
	for area in _areas:
		if area.level_min <= level:
			first = area
	return first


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
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	columns.add_child(_build_areas())
	columns.add_child(_build_side())
	page.add_child(columns)
	var buttons := HBoxContainer.new()
	_back.text = "Back (Esc)"
	_back.pressed.connect(_on_back)
	_explore.text = "Explore"
	_explore.pressed.connect(_on_explore)
	for button: Button in [_back, _explore]:
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)
	page.add_child(buttons)


func _build_areas() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	column.add_child(_make_title("Wild areas"))
	var grid := GridContainer.new()
	grid.columns = AREA_COLUMNS
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	var level := CollectionTeam.average_level_of(_own)
	for area in _areas:
		var card := WildAreaCard.new()
		card.setup(area, level)
		card.pressed.connect(_on_card_pressed.bind(area))
		grid.add_child(card)
		_cards[area.id] = card
	column.add_child(grid)
	return column


func _build_side() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = SIDE_WIDTH
	column.add_theme_constant_override("separation", 12)
	column.add_child(_make_title("Your team"))
	_team.columns = TEAM_COLUMNS
	for beast in _own:
		var tile := RosterTile.new()
		tile.setup_beast(beast)
		# Only shows the beast: the team is changed in the team select.
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_team.add_child(tile)
	column.add_child(_team)
	_problem.text = WildEncounter.team_problem(_own)
	_problem.visible = not _problem.text.is_empty()
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_problem.add_theme_color_override("font_color", WildAreaCard.WARNING_COLOR)
	column.add_child(_problem)
	_explore.disabled = _problem.visible
	column.add_child(_make_title("Seal stones"))
	var lines := PackedStringArray()
	for seal in SealCatalog.load_seals():
		lines.append("%s: %d" % [seal.display_name, _save.inventory.count_of(seal.id)])
	lines.append("Coins: %d" % _save.inventory.get_coins())
	_goods.text = "\n".join(lines)
	column.add_child(_goods)
	_mage.text = "Mage"
	_mage.focus_mode = Control.FOCUS_NONE
	_mage.pressed.connect(_on_mage)
	column.add_child(_mage)
	return column


func _make_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	return label


func _show_picked(area: WildAreaData) -> void:
	_picked = area
	for id: StringName in _cards:
		(_cards[id] as WildAreaCard).set_pressed_no_signal(id == area.id)


## Remembers the area for the next visit. Only the player's own pick: the area picked at first
## keeps following the team's level.
func _on_card_pressed(area: WildAreaData) -> void:
	_show_picked(area)
	var session := _session()
	if session != null:
		session.wild_area = area


func _session() -> Node:
	return get_node_or_null(ActiveSave.SESSION_PATH)


func _on_explore() -> void:
	var session := _session()
	if session != null:
		session.start_wild_battle(_picked)


func _on_mage() -> void:
	var session := _session()
	if session != null:
		session.go_to_mage(session.WILD_SCENE)


func _on_back() -> void:
	var session := _session()
	if session != null:
		session.go_to_team_select()
