extends GutTest
## Tests for SlotCard and RosterTile: the team select slot cards and roster tiles.

const Fx = preload("res://tests/helpers/fixtures.gd")
const CREATURE_TYPES_DIR := "res://data/creature_types"

var _types: Array[CreatureTypeData] = []


func before_each() -> void:
	_types.assign([Fx.creature_type(&"rock"), Fx.creature_type(&"aquatic")])


func _card(look_right := false, types: Array[CreatureTypeData] = _types) -> SlotCard:
	var card := SlotCard.new()
	card.setup(Color.RED, look_right, types)
	add_child_autofree(card)
	return card


func _real_species() -> BeastSpeciesData:
	return load("res://data/species/glutschwinge.tres") as BeastSpeciesData


func _real_types() -> Array[CreatureTypeData]:
	var types: Array[CreatureTypeData] = []
	for file in DirAccess.get_files_at(CREATURE_TYPES_DIR):
		if file.ends_with(".tres"):
			types.append(load(CREATURE_TYPES_DIR.path_join(file)) as CreatureTypeData)
	return types


## The BeastPortraits below [param root].
func _portraits(root: Node) -> Array:
	return root.find_children("*", "TextureRect", true, false).filter(
		func(node: Node) -> bool: return node is BeastPortrait
	)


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
	var style := card.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(style.border_color, SlotCard.SELECTED_BORDER)
	assert_eq(style.border_width_left, SlotCard.SELECTED_BORDER_WIDTH)
	card.set_selected(false)
	assert_false(card.is_selected())
	style = card.get_theme_stylebox("normal") as StyleBoxFlat
	assert_eq(style.border_color, Color.RED, "the team colour")
	assert_eq(style.border_width_left, SlotCard.BORDER_WIDTH)


func test_the_content_fits_inside_the_card_for_every_member_kind() -> void:
	var card := _card(false, _real_types())
	var species := Fx.species(_real_types().slice(0, 2))
	species.display_name = "A Very Long Beast Name Indeed"
	var inner := SlotCard.SIZE - Vector2.ONE * 2 * SlotCard.INSET
	var members := [
		null, TeamMember.of(species), TeamMember.random_pick(), Fx.dummy_member(_real_types()[0])
	]
	for member: TeamMember in members:
		card.show_member(member)
		await wait_process_frames(1)
		var kind := card.get_title()
		var bounds := Rect2(Vector2.ONE * SlotCard.INSET, inner)
		for child: Control in card.get_children():
			var needed := child.get_combined_minimum_size()
			assert_lte(needed.x, inner.x, "%s: content width" % kind)
			assert_lte(needed.y, inner.y, "%s: content height" % kind)
			assert_true(bounds.encloses(child.get_rect()), "%s: inside the border" % kind)


func test_cards_and_tiles_take_no_keyboard_focus() -> void:
	var tile := RosterTile.new()
	add_child_autofree(tile)
	tile.setup_text("Random", "")
	assert_eq(_card().focus_mode, Control.FOCUS_NONE, "slot card")
	assert_eq(tile.focus_mode, Control.FOCUS_NONE, "roster tile")


## Child controls of a Button must let clicks through to it; only the type picker of a
## dummy slot takes clicks itself.
func test_only_the_type_picker_takes_the_mouse() -> void:
	var card := _card()
	card.show_member(TeamMember.of(_real_species()))
	var tile := RosterTile.new()
	add_child_autofree(tile)
	tile.setup_species(_real_species())
	for root: Control in [card, tile]:
		var controls := root.find_children("*", "Control", true, false)
		assert_gt(controls.size(), 3, "%s has content" % root.get_class())
		for node: Control in controls:
			if node == card.get_type_picker() or card.get_type_picker().is_ancestor_of(node):
				continue
			if node == card.get_clear_button():
				continue
			assert_eq(node.mouse_filter, Control.MOUSE_FILTER_IGNORE, str(node.get_path()))


func test_showing_the_same_species_keeps_its_portrait() -> void:
	var card := _card()
	var species := _real_species()
	card.show_member(TeamMember.of(species))
	var before := _portraits(card)
	card.show_member(TeamMember.of(species))
	await wait_process_frames(1)
	assert_eq(before.size(), 1)
	assert_eq(_portraits(card), before, "the same instance, not rebuilt")


func test_a_replaced_portrait_is_hidden_until_it_is_freed() -> void:
	var card := _card()
	card.show_member(TeamMember.of(_real_species()))
	var old: BeastPortrait = _portraits(card)[0]
	card.show_member(null)
	assert_false(old.visible)
	await wait_process_frames(1)
	assert_eq(_portraits(card), [])


## Own cards (left) look right, enemy cards look left, whatever the team colour.
func test_portraits_look_the_requested_way() -> void:
	var left := _card(true)
	var right := _card(false)
	left.show_member(TeamMember.of(_real_species()))
	right.show_member(TeamMember.of(_real_species()))
	var left_camera: Camera3D = left.find_children("*", "Camera3D", true, false)[0]
	var right_camera: Camera3D = right.find_children("*", "Camera3D", true, false)[0]
	assert_lt(left_camera.position.x, right_camera.position.x)


func test_roster_tile_shows_the_species() -> void:
	var tile := RosterTile.new()
	add_child_autofree(tile)
	var species := Fx.species([Fx.creature_type(&"rock")])
	tile.setup_species(species)
	assert_eq(tile.species, species)
	assert_eq(tile.get_title(), "Test Beast")
	assert_eq(tile.get_detail(), "Rock")


func test_a_text_tile_shows_its_two_lines() -> void:
	var tile := RosterTile.new()
	add_child_autofree(tile)
	tile.setup_text("Random", "enemy only")
	assert_null(tile.species)
	assert_eq(tile.get_title(), "Random")
	assert_eq(tile.get_detail(), "enemy only")


func test_an_unavailable_tile_is_dimmed() -> void:
	var tile := RosterTile.new()
	add_child_autofree(tile)
	tile.setup_species(Fx.species())
	tile.set_available(false)
	assert_true(tile.disabled)
	assert_eq(tile.modulate, RosterTile.UNAVAILABLE_MODULATE)
	tile.set_available(true)
	assert_false(tile.disabled)
	assert_eq(tile.modulate, Color.WHITE)


## A Button does not lay out its children: long texts must wrap or trim, not spill out.
func test_the_content_fits_inside_the_tile() -> void:
	var text_tile := RosterTile.new()
	add_child_autofree(text_tile)
	text_tile.setup_text("Random", "enemy only: drawn at the start of the battle")
	var beast_tile := RosterTile.new()
	add_child_autofree(beast_tile)
	var species := Fx.species(_real_types().slice(0, 2))
	species.display_name = "A Very Long Beast Name Indeed"
	beast_tile.setup_species(species)
	await wait_process_frames(1)
	for tile: RosterTile in [text_tile, beast_tile]:
		for child: Control in tile.get_children():
			var needed := child.get_combined_minimum_size()
			assert_lte(needed.x, RosterTile.SIZE.x, "%s: content width" % tile.get_title())
			assert_lte(needed.y, RosterTile.SIZE.y, "%s: content height" % tile.get_title())


func test_only_a_filled_slot_can_be_cleared() -> void:
	var card := _card()
	watch_signals(card)
	card.show_member(null)
	assert_false(card.get_clear_button().visible)
	card.show_member(TeamMember.random_pick())
	assert_true(card.get_clear_button().visible)
	card.get_clear_button().pressed.emit()
	assert_signal_emitted(card, "clear_pressed")
