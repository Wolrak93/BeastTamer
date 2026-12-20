class_name SaveSelectScreen
extends Control
## The save select screen, the main scene (Individual beasts spec §8.2): one card per save slot.
## New game and Continue open the team select through GameSession; Delete asks first.

## Node path of the GameSession autoload (see BattleScene.SESSION_PATH).
const SESSION_PATH := "/root/GameSession"
const BACKGROUND := Color(0.1, 0.11, 0.14)

var _cards: Array[SaveSlotCard] = []
var _confirm := ConfirmationDialog.new()
var _pending_delete := 0


func _ready() -> void:
	_build()
	refresh()


## Shows the current state of every slot.
func refresh() -> void:
	var slots: SaveSlots = _session().slots
	for index in _cards.size():
		_cards[index].show_info(slots.get_info(index + 1))


## The card of slot [param slot] (1..SaveStore.SLOT_COUNT).
func get_slot_card(slot: int) -> SaveSlotCard:
	return _cards[slot - 1]


func get_confirm_dialog() -> ConfirmationDialog:
	return _confirm


func _session() -> Node:
	return get_node(SESSION_PATH)


func _build() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 24)
	center.add_child(page)
	var title := Label.new()
	title.text = "BeastTamer"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	page.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	page.add_child(row)
	for slot in range(1, SaveStore.SLOT_COUNT + 1):
		var card := SaveSlotCard.new()
		card.new_game_pressed.connect(_on_new_game.bind(slot))
		card.continue_pressed.connect(_on_continue.bind(slot))
		card.delete_pressed.connect(_on_delete.bind(slot))
		row.add_child(card)
		_cards.append(card)
	_confirm.title = "Delete save"
	_confirm.confirmed.connect(_on_delete_confirmed)
	add_child(_confirm)


func _on_new_game(slot: int) -> void:
	if not _session().new_game(slot):
		refresh()


func _on_continue(slot: int) -> void:
	if not _session().continue_game(slot):
		refresh()


func _on_delete(slot: int) -> void:
	_pending_delete = slot
	_confirm.dialog_text = "Delete the save in slot %d? This cannot be undone." % slot
	_confirm.popup_centered()


func _on_delete_confirmed() -> void:
	if _pending_delete > 0:
		_session().delete_slot(_pending_delete)
		_pending_delete = 0
	refresh()
