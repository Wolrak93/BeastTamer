class_name PairPanel
extends VBoxContainer
## The middle of the breeding screen (Breeding spec §9.1): the picked pair, the species of the
## child, the warning for relatives, "Swap" and "Breed". Shows data only.

signal breed_requested
## Two genderless parents exchange their roles.
signal swap_requested

const RELATED_WARNING := "Closely related: higher risk of ailments"
const WARNING_COLOR := Color(1.0, 0.75, 0.3)
const HINT_FIRST := "Pick two beasts"
const HINT_SECOND := "Pick a partner"

## Mother and father once the pair is complete.
var _summaries: Array[BeastSummary] = [BeastSummary.new(), BeastSummary.new()]
var _child := Label.new()
var _warning := Label.new()
var _swap := Button.new()
var _breed := Button.new()


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "Breeding pair"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)
	# Scrolls when the window is low, so the buttons stay visible.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var parents := HBoxContainer.new()
	parents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parents.add_theme_constant_override("separation", 16)
	for summary in _summaries:
		parents.add_child(summary)
	scroll.add_child(parents)
	add_child(scroll)
	_warning.add_theme_color_override("font_color", WARNING_COLOR)
	for label: Label in [_child, _warning]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(label)
	var buttons := HBoxContainer.new()
	_swap.text = "Swap"
	_swap.tooltip_text = "Exchange mother and father"
	_swap.pressed.connect(func() -> void: swap_requested.emit())
	_breed.text = "Breed"
	_breed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_breed.pressed.connect(func() -> void: breed_requested.emit())
	for button: Button in [_swap, _breed]:
		button.focus_mode = Control.FOCUS_NONE
		buttons.add_child(button)
	add_child(buttons)


## Call before show_pair.
func setup(stat_config: StatConfig) -> void:
	for summary in _summaries:
		summary.setup(stat_config)


func show_pair(pair: BreedingPair) -> void:
	var complete := pair.is_complete()
	if complete:
		_summaries[0].show_beast(pair.get_mother(), "Mother")
		_summaries[1].show_beast(pair.get_father(), "Father", false)
	elif pair.first != null:
		_summaries[0].show_beast(pair.first, "Parent")
		_summaries[1].show_hint(HINT_SECOND)
	else:
		_summaries[0].show_hint(HINT_FIRST)
		_summaries[1].show_hint("")
	_summaries[1].visible = pair.first != null
	_child.text = "Child: %s" % pair.get_mother().species.display_name if complete else ""
	_warning.text = RELATED_WARNING if pair.is_related() else ""
	_warning.visible = pair.is_related()
	_swap.visible = pair.can_swap()
	_breed.disabled = not complete


## 0 = left (the mother of a complete pair), 1 = right.
func get_summary(index: int) -> BeastSummary:
	return _summaries[index]


func get_child_text() -> String:
	return _child.text


func get_warning() -> String:
	return _warning.text


func get_swap_button() -> Button:
	return _swap


func get_breed_button() -> Button:
	return _breed
