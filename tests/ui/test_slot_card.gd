extends GutTest
## Tests for SlotCard and RosterTile: the team select slot cards and roster tiles.

const Fx = preload("res://tests/helpers/fixtures.gd")

var _types: Array[CreatureTypeData] = []


func before_each() -> void:
	_types.assign([Fx.creature_type(&"rock"), Fx.creature_type(&"aquatic")])


func _card() -> SlotCard:
	var card := SlotCard.new()
	card.setup(Color.RED, _types)
	add_child_autofree(card)
	return card


func test_an_empty_slot_says_so() -> void:
	var card := _card()
	card.show_member(null)
	assert_eq(card.get_title(), "Empty")
	assert_false(card.get_type_picker().visible)


func test_a_species_shows_its_name() -> void:
	var card := _card()
	var species := Fx.species()
	card.show_member(TeamMember.of(species))
	assert_eq(card.get_title(), "Test Beast")


func test_a_random_slot_shows_random() -> void:
	var card := _card()
	card.show_member(TeamMember.random_pick())
	assert_eq(card.get_title(), "Random")


func test_a_dummy_shows_its_type_picker_with_its_type() -> void:
	var card := _card()
	card.show_member(Fx.dummy_member(_types[1]))
	assert_eq(card.get_title(), "Training Dummy")
	assert_true(card.get_type_picker().visible)
	assert_eq(card.get_type_picker().selected, 1)


func test_picking_a_type_reports_it() -> void:
	var card := _card()
	card.show_member(Fx.dummy_member(_types[0]))
	watch_signals(card)
	card.get_type_picker().select(1)
	card.get_type_picker().item_selected.emit(1)
	assert_signal_emitted_with_parameters(card, "dummy_type_picked", [_types[1]])


func test_selected_state() -> void:
	var card := _card()
	card.set_selected(true)
	assert_true(card.is_selected())
	card.set_selected(false)
	assert_false(card.is_selected())


func test_roster_tile_shows_the_species() -> void:
	var tile := RosterTile.new()
	add_child_autofree(tile)
	var species := Fx.species([Fx.creature_type(&"rock")])
	tile.setup_species(species)
	assert_eq(tile.species, species)
	assert_eq(tile.get_title(), "Test Beast")
	assert_eq(tile.get_detail(), "Rock")
