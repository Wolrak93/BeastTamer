class_name BattleHud
extends CanvasLayer
## Beast cards along the screen edges: team 0 (the player) on the left, the opposing
## team on the right. Any team other than 0 also goes right (only 2 teams for now).

const EDGE_MARGIN := 12.0
const CARD_SPACING := 8

var _left: VBoxContainer
var _right: VBoxContainer
var _cards: Dictionary = {}  # team -> Array[BeastCard]


func setup(actors: Array) -> void:
	_left = _make_column(false)
	_right = _make_column(true)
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
