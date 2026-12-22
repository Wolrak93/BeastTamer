class_name BeastListPanel
extends VBoxContainer
## The own beasts as tiles, sorted by level or species: the left side of the collection screen
## (Individual beasts spec §8.4) and of the breeding screen (Breeding spec §9.1). Team members are
## marked, selected tiles pressed in, blocked ones dimmed. Shows data only: a click emits
## [signal beast_selected].

signal beast_selected(beast: BeastInstance)

const TEAM_MARK := "In your team"

## Tiles per row. Set the options before [method show_beasts].
var columns := 3
## Whether every tile names the sex of its beast.
var show_sex := false
## Added to the roster tile height: a tile can carry a wrapped detail line (species and level) plus
## marks below it, and a Button does not grow for its children.
var tile_extra_height := 28

var _beasts: Array[BeastInstance] = []
var _team: Array = []
var _shown: Array[BeastInstance] = []
## Beast id -> RosterTile.
var _tiles := {}
var _selected_ids: Array[int] = []
## Beast id -> why it cannot be picked.
var _blocked := {}
var _sort := OptionButton.new()
var _grid := GridContainer.new()
var _empty := Label.new()


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Your beasts"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	# Item index = CollectionSort.Order.
	_sort.add_item("Sort: Level")
	_sort.add_item("Sort: Species")
	_sort.focus_mode = Control.FOCUS_NONE
	_sort.item_selected.connect(func(_index: int) -> void: _rebuild())
	header.add_child(_sort)
	add_child(header)
	_empty.text = "No beasts"
	_empty.visible = false
	add_child(_empty)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(_grid)
	add_child(scroll)


## Shows [param beasts] in the picked order; [param team] holds the own team's beast ids
## (SaveData.team). Keeps the selected beast pressed in.
func show_beasts(beasts: Array[BeastInstance], team: Array) -> void:
	_beasts = beasts.duplicate()
	_team = team.duplicate()
	_rebuild()


## Presses in the tile of [param beast_id]; 0 = no tile.
func select(beast_id: int) -> void:
	select_all([beast_id])


## Presses in exactly the tiles of [param beast_ids].
func select_all(beast_ids: Array[int]) -> void:
	_selected_ids = beast_ids.duplicate()
	for id: int in _tiles:
		(_tiles[id] as RosterTile).set_pressed_no_signal(_selected_ids.has(id))


## Dims the beasts in [param reasons] (beast id -> reason) and shows their reason; all others can
## be picked.
func set_blocked(reasons: Dictionary) -> void:
	_blocked = reasons.duplicate()
	for id: int in _tiles:
		var reason: String = _blocked.get(id, "")
		(_tiles[id] as RosterTile).set_note(reason)
		(_tiles[id] as RosterTile).set_available(reason.is_empty())


## The beasts in the order they are shown.
func get_shown_beasts() -> Array[BeastInstance]:
	return _shown.duplicate()


func get_tile(beast_id: int) -> RosterTile:
	return _tiles.get(beast_id)


func get_sort_picker() -> OptionButton:
	return _sort


func is_empty_note_visible() -> bool:
	return _empty.visible


func _rebuild() -> void:
	for tile: RosterTile in _tiles.values():
		_grid.remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	_grid.columns = columns
	_shown = CollectionSort.sorted(_beasts, _sort.selected as CollectionSort.Order)
	for beast in _shown:
		var tile := RosterTile.new()
		tile.setup_beast(beast)
		tile.custom_minimum_size.y = RosterTile.SIZE.y + tile_extra_height
		tile.toggle_mode = true
		if show_sex:
			tile.add_detail_line(Sex.display_name(beast.sex))
		if _team.has(beast.id):
			tile.add_detail_line(TEAM_MARK)
		tile.pressed.connect(func() -> void: beast_selected.emit(beast))
		_grid.add_child(tile)
		_tiles[beast.id] = tile
	_empty.visible = _shown.is_empty()
	select_all(_selected_ids)
	set_blocked(_blocked)
