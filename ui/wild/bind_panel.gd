class_name BindPanel
extends VBoxContainer
## One defeated wild beast in the BindDialog (Obtaining beasts spec §6.2): the beast, a picker with
## the owned seals that fit, and "Bind".

## The player wants to bind [member beast] with [method get_picked_seal].
signal bind_requested

const WIDTH := 440
const IVS_PER_ROW := 3
const JOINED_COLOR := Color(0.55, 0.9, 0.55)
const MISSING_COLOR := Color(1.0, 0.6, 0.35)

var beast: BeastInstance

var _summary := BeastSummary.new()
var _picker := OptionButton.new()
var _note := Label.new()
var _bind := Button.new()
## The seals in the picker, in item order.
var _offered: Array[SealData] = []


func _init() -> void:
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 8)
	_summary.set_ivs_per_row(IVS_PER_ROW)
	_summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_summary)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_note)
	_picker.focus_mode = Control.FOCUS_NONE
	add_child(_picker)
	_bind.text = "Bind"
	_bind.focus_mode = Control.FOCUS_NONE
	_bind.pressed.connect(func() -> void: bind_requested.emit())
	add_child(_bind)


func setup(wild_beast: BeastInstance, stat_config: StatConfig) -> void:
	beast = wild_beast
	_summary.setup(stat_config)
	_summary.show_beast(beast)


## Shows which of [param seals] (every kind, weakest first) in [param inventory] fit. The picked one
## stays picked while there is one left; otherwise the weakest is suggested.
func refresh(seals: Array[SealData], inventory: Inventory) -> void:
	var joined := beast.id != 0
	var picked := get_picked_seal()
	_offered.clear()
	if not joined:
		_offered = inventory.owned_for(seals, beast.level)
	_picker.clear()
	for seal in _offered:
		_picker.add_item("%s (%d)" % [seal.display_name, inventory.count_of(seal.id)])
	if not _offered.is_empty():
		_picker.select(maxi(_offered.find(picked), 0))
	_picker.visible = not _offered.is_empty()
	_bind.visible = not joined
	_bind.disabled = _offered.is_empty()
	_note.visible = _offered.is_empty()
	_note.text = "Joined your collection" if joined else _needed_text(seals)
	_note.add_theme_color_override("font_color", JOINED_COLOR if joined else MISSING_COLOR)


## Null when no owned seal fits or the beast has joined.
func get_picked_seal() -> SealData:
	return _offered[_picker.selected] if not _offered.is_empty() else null


func get_summary() -> BeastSummary:
	return _summary


func get_seal_picker() -> OptionButton:
	return _picker


func get_note() -> String:
	return _note.text


func get_bind_button() -> Button:
	return _bind


func _needed_text(seals: Array[SealData]) -> String:
	var needed := SealCatalog.weakest_for(seals, beast.level)
	if needed == null:
		return "No seal is strong enough"
	var text := "Needs a %s" % needed.display_name
	return text if needed == seals.back() else text + " or a stronger one"
