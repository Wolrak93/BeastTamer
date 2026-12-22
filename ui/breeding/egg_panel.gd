class_name EggPanel
extends VBoxContainer
## The right side of the breeding screen (Breeding spec §9.1): every egg with its species, its
## parents and the remaining time, or "Hatch" once it is ready. It never tells anything else about
## the child. Shows data only.

signal hatch_requested(egg: Egg)

const READY_TEXT := "Ready to hatch"

var _genetics: GeneticsConfig
var _eggs: Array[Egg] = []
## Per egg: {title, parents, time: Label, hatch: Button}.
var _rows: Array[Dictionary] = []
var _list := VBoxContainer.new()
var _empty := Label.new()


func _init() -> void:
	add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "Eggs"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)
	_empty.text = "No eggs"
	add_child(_empty)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	add_child(scroll)


## "1:00:00", "59:59" or "0:05" for [param seconds].
static func format_time(seconds: int) -> String:
	var hours := seconds / 3600
	var minutes := seconds / 60 % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, seconds % 60]
	return "%d:%02d" % [minutes, seconds % 60]


## [param genetics]: the incubation time. Call before show_eggs.
func setup(genetics: GeneticsConfig) -> void:
	_genetics = genetics


## Lists [param eggs]; [param collection] names the parents, [param now] is the Unix time.
func show_eggs(eggs: Array[Egg], collection: Collection, now: int) -> void:
	for row in _list.get_children():
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	_eggs = eggs.duplicate()
	for egg in _eggs:
		_add_row(egg, collection)
	_empty.visible = _eggs.is_empty()
	update_time(now)


## Updates the remaining times only.
func update_time(now: int) -> void:
	for index in _eggs.size():
		var left := _eggs[index].remaining_seconds(now, _genetics)
		(_rows[index]["time"] as Label).text = format_time(left) if left > 0 else READY_TEXT
		(_rows[index]["hatch"] as Button).visible = left == 0


func is_empty_note_visible() -> bool:
	return _empty.visible


func get_title(index: int) -> String:
	return (_rows[index]["title"] as Label).text


func get_parents_text(index: int) -> String:
	return (_rows[index]["parents"] as Label).text


func get_time_text(index: int) -> String:
	return (_rows[index]["time"] as Label).text


func get_hatch_button(index: int) -> Button:
	return _rows[index]["hatch"]


func _add_row(egg: Egg, collection: Collection) -> void:
	var panel := PanelContainer.new()
	var box := VBoxContainer.new()
	panel.add_child(box)
	var row := {"title": Label.new(), "parents": Label.new(), "time": Label.new()}
	(row["title"] as Label).text = "%s egg" % egg.child.species.display_name
	(row["parents"] as Label).text = (
		"%s × %s"
		% [
			Kinship.ancestor_name(egg.child.mother_id, collection),
			Kinship.ancestor_name(egg.child.father_id, collection),
		]
	)
	(row["parents"] as Label).add_theme_font_size_override("font_size", 14)
	for label: Label in row.values():
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	var hatch := Button.new()
	hatch.text = "Hatch"
	hatch.focus_mode = Control.FOCUS_NONE
	hatch.pressed.connect(func() -> void: hatch_requested.emit(egg))
	box.add_child(hatch)
	row["hatch"] = hatch
	_rows.append(row)
	_list.add_child(panel)
