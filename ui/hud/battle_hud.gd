class_name BattleHud
extends CanvasLayer
## Beast cards along the screen edges: team 0 (the player) on the left, the opposing
## team on the right. Any team other than 0 also goes right (only 2 teams for now).
## At the bottom: the Focus gauge and the ability bar of the player's selected beast.
## A faint blue tint covers the screen while Focus slow motion is active.

const EDGE_MARGIN := 12.0
const CARD_SPACING := 8
## Room below the ability bar (help line of the sandbox).
const BAR_BOTTOM_MARGIN := 64.0
const FOCUS_TINT := Color(0.35, 0.55, 1.0, 0.1)

var _left: VBoxContainer
var _right: VBoxContainer
var _cards: Dictionary = {}  # team -> Array[BeastCard]
var _ability_bar: AbilityBar
var _focus_gauge: FocusGauge
var _focus_tint: ColorRect
var _focus_meter: FocusMeter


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


func _process(_delta: float) -> void:
	if _focus_meter != null:
		_focus_tint.visible = _focus_meter.is_active()


func get_cards(team: int) -> Array[BeastCard]:
	if _cards.has(team):
		return _cards[team]
	var empty: Array[BeastCard] = []
	return empty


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
