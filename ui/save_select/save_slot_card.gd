class_name SaveSlotCard
extends PanelContainer
## One slot on the save select screen (Individual beasts spec §8.2): its summary and the buttons
## that fit its state: New game when empty, Continue and Delete when it holds a save, only Delete
## when the save cannot be read.

signal new_game_pressed
signal continue_pressed
signal delete_pressed

const MIN_SIZE := Vector2(260, 180)

var _title := Label.new()
var _summary := Label.new()
var _new_game := Button.new()
var _continue := Button.new()
var _delete := Button.new()


func _init() -> void:
	custom_minimum_size = MIN_SIZE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_title.add_theme_font_size_override("font_size", 22)
	box.add_child(_title)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_summary)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	_new_game.text = "New game"
	_new_game.pressed.connect(new_game_pressed.emit)
	buttons.add_child(_new_game)
	_continue.text = "Continue"
	_continue.pressed.connect(continue_pressed.emit)
	buttons.add_child(_continue)
	_delete.text = "Delete"
	_delete.pressed.connect(delete_pressed.emit)
	buttons.add_child(_delete)


func show_info(info: SlotInfo) -> void:
	_title.text = "Slot %d" % info.slot
	_new_game.visible = info.state == SlotInfo.State.EMPTY
	_continue.visible = info.state == SlotInfo.State.OK
	_delete.visible = info.state != SlotInfo.State.EMPTY
	match info.state:
		SlotInfo.State.EMPTY:
			_summary.text = "Empty"
		SlotInfo.State.OK:
			_summary.text = (
				"%d beasts · highest level %d\nLast played %s"
				% [info.beast_count, info.highest_level, format_time(info.played_at)]
			)
		_:
			_summary.text = "This save cannot be read. Delete it to use the slot again."


func get_summary_text() -> String:
	return _summary.text


func get_new_game_button() -> Button:
	return _new_game


func get_continue_button() -> Button:
	return _continue


func get_delete_button() -> Button:
	return _delete


## [param unix] (seconds) as local "YYYY-MM-DD HH:MM".
static func format_time(unix: int) -> String:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	return Time.get_datetime_string_from_unix_time(unix + bias * 60, true).left(16)
