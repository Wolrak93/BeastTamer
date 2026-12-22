extends GutTest
## Tests for BeastListPanel, the collection screen's list (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData
var _panel: BeastListPanel


func before_each() -> void:
	# Ids 1–3: Glutschwinge (team), Felsbrecher (level 30), Dornranke.
	_save = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [1, 0])
	_save.collection.find(2).level = 30
	_panel = BeastListPanel.new()
	add_child_autofree(_panel)
	_panel.show_beasts(_save.collection.get_beasts(), _save.team)


func _ids() -> Array:
	return _panel.get_shown_beasts().map(func(beast: BeastInstance) -> int: return beast.id)


func test_shows_every_beast_by_level_first() -> void:
	assert_eq(_ids(), [2, 3, 1])
	assert_eq(_panel.get_tile(2).get_title(), "Felsbrecher")
	assert_false(_panel.is_empty_note_visible())


func test_the_sort_picker_switches_to_species() -> void:
	_panel.get_sort_picker().select(CollectionSort.Order.SPECIES)
	_panel.get_sort_picker().item_selected.emit(CollectionSort.Order.SPECIES)
	assert_eq(_ids(), [3, 2, 1])


func test_team_members_are_marked() -> void:
	assert_string_contains(_panel.get_tile(1).get_detail(), "In your team")
	assert_false(_panel.get_tile(2).get_detail().contains("In your team"))
	assert_gt(_panel.get_tile(1).custom_minimum_size.y, RosterTile.SIZE.y)


func test_a_click_emits_the_beast() -> void:
	watch_signals(_panel)
	_panel.get_tile(3).pressed.emit()
	assert_signal_emitted_with_parameters(_panel, "beast_selected", [_save.collection.find(3)])


func test_select_presses_only_that_tile() -> void:
	_panel.select(3)
	assert_true(_panel.get_tile(3).button_pressed)
	assert_false(_panel.get_tile(2).button_pressed)
	_panel.select(0)
	assert_false(_panel.get_tile(3).button_pressed)


func test_the_selection_survives_a_rebuild() -> void:
	_panel.select(3)
	_panel.show_beasts(_save.collection.get_beasts(), _save.team)
	assert_true(_panel.get_tile(3).button_pressed)


func test_an_empty_collection_shows_the_note() -> void:
	var none: Array[BeastInstance] = []
	_panel.show_beasts(none, [])
	assert_true(_panel.is_empty_note_visible())
	assert_eq(_panel.get_shown_beasts().size(), 0)


func test_blocked_beasts_are_dimmed_and_say_why() -> void:
	_panel.set_blocked({3: "Same sex"})
	assert_true(_panel.get_tile(3).disabled)
	assert_string_ends_with(_panel.get_tile(3).get_detail(), "\nSame sex")
	assert_false(_panel.get_tile(2).disabled)
	_panel.get_sort_picker().select(CollectionSort.Order.SPECIES)
	_panel.get_sort_picker().item_selected.emit(CollectionSort.Order.SPECIES)
	assert_true(_panel.get_tile(3).disabled, "also after sorting")
	_panel.set_blocked({})
	assert_false(_panel.get_tile(3).disabled)
	assert_false(_panel.get_tile(3).get_detail().contains("Same sex"))


func test_several_beasts_can_be_pressed_in() -> void:
	_panel.select_all([1, 3])
	assert_true(_panel.get_tile(1).button_pressed)
	assert_true(_panel.get_tile(3).button_pressed)
	assert_false(_panel.get_tile(2).button_pressed)


func test_the_sex_is_shown_when_asked() -> void:
	assert_false(_panel.get_tile(2).get_detail().contains("Genderless"))
	_panel.show_sex = true
	_panel.show_beasts(_save.collection.get_beasts(), [])
	assert_string_contains(_panel.get_tile(2).get_detail(), "Genderless")
