class_name BeastCard
extends PanelContainer
## HUD card for one beast: portrait, name, HP bar, HP numbers and stance. Greyed out when
## dead; highlighted while it is the player's selected beast.
## Mirrored cards (right screen edge) put the portrait on the outside right.

const PORTRAIT_SIZE := 64
const INFO_WIDTH := 140
const BACKGROUND := Color(0.08, 0.09, 0.11, 0.8)
const BAR_BACKGROUND := Color(0.0, 0.0, 0.0, 0.6)
const DEAD_MODULATE := Color(1, 1, 1, 0.4)
const HIGHLIGHT_BACKGROUND := Color(0.2, 0.22, 0.27, 0.9)
const STANCE_COLOR := Color(0.75, 0.78, 0.85)

var actor: BeastActor
var mirrored := false
var portrait: BeastPortrait

var _name_label: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _stance_label: Label
var _normal_style: StyleBoxFlat
var _highlight_style: StyleBoxFlat
var _highlighted := false
var _shown_hp := -1.0
var _shown_dead := false


func setup(beast_actor: BeastActor, mirror: bool) -> void:
	actor = beast_actor
	mirrored = mirror
	var team_color := actor.get_team_color()
	_normal_style = _make_panel_style(team_color, BACKGROUND, 0)
	_highlight_style = _make_panel_style(team_color, HIGHLIGHT_BACKGROUND, 2)
	add_theme_stylebox_override("panel", _normal_style)

	portrait = BeastPortrait.new()
	portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
	portrait.setup(actor.state.species, not mirrored, actor.appearance)

	var info := VBoxContainer.new()
	info.custom_minimum_size.x = INFO_WIDTH
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 3)
	_name_label = _make_label(actor.state.species.display_name, 17)
	_hp_bar = _make_hp_bar(team_color)
	_hp_label = _make_label("", 13)
	_stance_label = _make_label("", 12)
	_stance_label.add_theme_color_override("font_color", STANCE_COLOR)
	info.add_child(_name_label)
	info.add_child(_hp_bar)
	info.add_child(_hp_label)
	info.add_child(_stance_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for part: Control in [info, portrait] if mirrored else [portrait, info]:
		row.add_child(part)
	_refresh()


func get_display_name() -> String:
	return _name_label.text


func get_hp_text() -> String:
	return _hp_label.text


func get_hp_fraction() -> float:
	return _hp_bar.value


func is_shown_dead() -> bool:
	return _shown_dead


func get_stance_text() -> String:
	return _stance_label.text


func set_highlighted(value: bool) -> void:
	_highlighted = value
	add_theme_stylebox_override("panel", _highlight_style if value else _normal_style)


func is_highlighted() -> bool:
	return _highlighted


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if actor == null or not is_instance_valid(actor):
		return
	_stance_label.text = actor.state.stance.display_name
	var hp := actor.state.hp
	if hp == _shown_hp:
		return
	_shown_hp = hp
	_hp_bar.value = hp / actor.state.max_hp
	_hp_label.text = "%d / %d" % [ceili(hp), ceili(actor.state.max_hp)]
	_shown_dead = not actor.state.is_alive()
	modulate = DEAD_MODULATE if _shown_dead else Color.WHITE


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_RIGHT if mirrored else HORIZONTAL_ALIGNMENT_LEFT
	)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	return label


func _make_hp_bar(color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.0
	bar.show_percentage = false
	bar.custom_minimum_size.y = 10
	bar.fill_mode = (ProgressBar.FILL_END_TO_BEGIN if mirrored else ProgressBar.FILL_BEGIN_TO_END)
	bar.add_theme_stylebox_override("background", _make_flat(BAR_BACKGROUND, 3))
	bar.add_theme_stylebox_override("fill", _make_flat(color, 3))
	return bar


## Thick team-coloured edge on the screen side; [param outline] px white frame elsewhere.
func _make_panel_style(team_color: Color, background: Color, outline: int) -> StyleBoxFlat:
	var style := _make_flat(background, 8)
	style.set_content_margin_all(8)
	style.border_color = team_color if outline == 0 else Color.WHITE
	style.set_border_width_all(outline)
	if mirrored:
		style.border_width_right = 4
	else:
		style.border_width_left = 4
	return style


func _make_flat(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style
