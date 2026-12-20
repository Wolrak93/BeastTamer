class_name SaveSelectScreen
extends Control
## The save select screen, the main scene (Individual beasts spec §8.2): one card per save slot.
## New game and Continue open the team select through GameSession; Delete asks first. A failed
## action is shown below the cards.

## Node path of the GameSession autoload (see BattleScene.SESSION_PATH).
const SESSION_PATH := "/root/GameSession"
const BACKGROUND := Color(0.1, 0.11, 0.14)

var _cards: Array[SaveSlotCard] = []
var _confirm := ConfirmationDialog.new()
var _pending_delete := 0
var _status := Label.new()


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


## The message of the last failed action; empty when there is none.
func get_status_text() -> String:
	return _status.text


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
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(_status)
	_confirm.title = "Delete save"
	_confirm.confirmed.connect(_on_delete_confirmed)
	_confirm.canceled.connect(_on_delete_canceled)
	add_child(_confirm)


func _on_new_game(slot: int) -> void:
	if not _session().new_game(slot):
		_fail("Slot %d: the new game could not be saved." % slot)


func _on_continue(slot: int) -> void:
	if not _session().continue_game(slot):
		_fail("Slot %d: the save could not be loaded." % slot)


func _on_delete(slot: int) -> void:
	_pending_delete = slot
	_confirm.dialog_text = "Delete the save in slot %d? This cannot be undone." % slot
	_confirm.popup_centered()


func _on_delete_confirmed() -> void:
	var slot := _pending_delete
	_pending_delete = 0
	if slot > 0 and _session().delete_slot(slot) != OK:
		_fail("Slot %d: the save could not be deleted." % slot)
		return
	_status.text = ""
	refresh()


func _on_delete_canceled() -> void:
	_pending_delete = 0


func _fail(message: String) -> void:
	_status.text = message
	refresh()
