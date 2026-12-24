class_name BattleHud
extends CanvasLayer
## Beast cards along the screen edges: team 0 (the player) on the left, the opposing
## team on the right. Any team other than 0 also goes right (only 2 teams for now).
## At the bottom: the Focus gauge and the ability bar of the player's selected beast.
## A faint blue tint covers the screen while Focus slow motion is active.
## In the middle: the "3, 2, 1, Fight!" countdown and the result screen at the end.
## In practice battles a damage meter sits at the top centre.

signal restart_requested
signal team_select_requested

const EDGE_MARGIN := 12.0
const CARD_SPACING := 8
## Room below the ability bar (help line of the battle scene).
const BAR_BOTTOM_MARGIN := 64.0
const FOCUS_TINT := Color(0.35, 0.55, 1.0, 0.1)
## Seconds "Fight!" stays on screen.
const FIGHT_TEXT_TIME := 0.8
const COUNTDOWN_FONT_SIZE := 96

var _left: VBoxContainer
var _right: VBoxContainer
var _cards: Dictionary = {}  # team -> Array[BeastCard]
var _ability_bar: AbilityBar
var _focus_gauge: FocusGauge
var _focus_tint: ColorRect
var _focus_meter: FocusMeter
var _bottom: VBoxContainer
var _countdown: Label
var _countdown_serial := 0
var _result: BattleResultPanel
var _damage_meter: DamageMeterPanel


func setup(actors: Array) -> void:
	_left = _make_column(false)
	_right = _make_column(true)
	_focus_tint = ColorRect.new()
	_focus_tint.color = FOCUS_TINT
	_focus_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_focus_tint.visible = false
	add_child(_focus_tint)
	var bottom := VBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 6)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_top = -BAR_BOTTOM_MARGIN
	bottom.offset_bottom = -BAR_BOTTOM_MARGIN
	add_child(bottom)
	_bottom = bottom
	_focus_gauge = FocusGauge.new()
	_focus_gauge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_focus_gauge.visible = false
	bottom.add_child(_focus_gauge)
	_ability_bar = AbilityBar.new()
	_ability_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom.add_child(_ability_bar)
	for actor: BeastActor in actors:
		var team := actor.state.team
		var on_right := team != 0
		var card := BeastCard.new()
		card.setup(actor, on_right)
		(_right if on_right else _left).add_child(card)
		if not _cards.has(team):
			var list: Array[BeastCard] = []
			_cards[team] = list
		(_cards[team] as Array[BeastCard]).append(card)
	_build_countdown()
	_result = BattleResultPanel.new()
	_result.set_anchors_preset(Control.PRESET_CENTER)
	_result.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result.restart_requested.connect(func() -> void: restart_requested.emit())
	_result.team_select_requested.connect(func() -> void: team_select_requested.emit())
	add_child(_result)
	_damage_meter = DamageMeterPanel.new()
	_damage_meter.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_damage_meter.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_damage_meter.offset_top = EDGE_MARGIN
	_damage_meter.visible = false
	add_child(_damage_meter)


## [param seconds_left] > 0: the big number; 0: "Fight!", which then fades out.
func show_countdown(seconds_left: int) -> void:
	_countdown_serial += 1
	_countdown.visible = true
	_countdown.modulate.a = 1.0
	if seconds_left > 0:
		_countdown.text = str(seconds_left)
		return
	_countdown.text = "Fight!"
	var serial := _countdown_serial
	var tween := create_tween()
	tween.tween_interval(FIGHT_TEXT_TIME * 0.5)
	tween.tween_property(_countdown, "modulate:a", 0.0, FIGHT_TEXT_TIME * 0.5)
	tween.tween_callback(
		func() -> void:
			if serial == _countdown_serial:
				_countdown.visible = false
	)


func is_countdown_shown() -> bool:
	return _countdown.visible


func get_countdown_text() -> String:
	return _countdown.text


## Shows the result screen and hides the ability bar / Focus gauge.
func show_result(winner: int, player_team: int, fight_seconds: float) -> void:
	_countdown.visible = false
	_bottom.visible = false
	_focus_tint.visible = false
	_focus_meter = null
	_result.show_result(winner, player_team, fight_seconds)


## The XP of the own beasts and the coins on the result panel (see BattleResultPanel.show_rewards).
func show_rewards(
	beasts: Array[BeastInstance],
	results: Array[LevelUpResult],
	xp_config: XpConfig,
	coins: int = 0,
) -> void:
	_result.show_rewards(beasts, results, xp_config, coins)


## Names the result buttons for a wild battle: "New encounter" and "Wild areas".
func show_wild_buttons() -> void:
	_result.show_wild_buttons()


func get_result_panel() -> BattleResultPanel:
	return _result


func is_result_shown() -> bool:
	return _result.visible


func get_result_title() -> String:
	return _result.get_title()


func get_result_detail() -> String:
	return _result.get_detail()


func get_restart_button() -> Button:
	return _result.get_restart_button()


func get_team_select_button() -> Button:
	return _result.get_team_select_button()


## Highlights [param actor]'s card and shows its abilities in the bar.
func set_selected(actor: BeastActor) -> void:
	for team: int in _cards:
		for card: BeastCard in _cards[team]:
			card.set_highlighted(card.actor == actor)
	_ability_bar.show_beast(actor)


func get_ability_bar() -> AbilityBar:
	return _ability_bar


## Shows the player's Focus meter (gauge + screen tint while active).
func set_focus(meter: FocusMeter) -> void:
	_focus_meter = meter
	_focus_gauge.show_meter(meter)
	_focus_gauge.visible = true


func get_focus_gauge() -> FocusGauge:
	return _focus_gauge


## Shows the practice battle's damage meter with [param total] and [param dps].
func show_damage_meter(total: int, dps: float) -> void:
	_damage_meter.set_values(total, dps)
	_damage_meter.visible = true


func get_damage_meter_panel() -> DamageMeterPanel:
	return _damage_meter


func _process(_delta: float) -> void:
	if _focus_meter != null:
		_focus_tint.visible = _focus_meter.is_active()


func get_cards(team: int) -> Array[BeastCard]:
	if _cards.has(team):
		return _cards[team]
	var empty: Array[BeastCard] = []
	return empty


func _build_countdown() -> void:
	_countdown = Label.new()
	_countdown.visible = false
	_countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown.set_anchors_preset(Control.PRESET_CENTER)
	_countdown.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_countdown.grow_vertical = Control.GROW_DIRECTION_BOTH
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown.add_theme_font_size_override("font_size", COUNTDOWN_FONT_SIZE)
	_countdown.add_theme_constant_override("outline_size", 12)
	_countdown.add_theme_color_override("font_outline_color", Color.BLACK)
	_countdown.add_theme_color_override("font_color", Color(1.0, 0.9, 0.4))
	add_child(_countdown)


func _make_column(on_right: bool) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", CARD_SPACING)
	if on_right:
		column.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		column.offset_left = -EDGE_MARGIN
		column.offset_right = -EDGE_MARGIN
	else:
		column.set_anchors_preset(Control.PRESET_TOP_LEFT)
		column.offset_left = EDGE_MARGIN
		column.offset_right = EDGE_MARGIN
	column.offset_top = EDGE_MARGIN
	column.offset_bottom = EDGE_MARGIN
	add_child(column)
	return column
