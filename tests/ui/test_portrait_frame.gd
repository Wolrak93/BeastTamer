extends GutTest
## Tests for PortraitFrame and the portraits of individual beasts (Breeding spec §6).

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")

var _save: SaveData


func before_each() -> void:
	_save = Fx.save_of(["glutschwinge", "glutschwinge"], [1, 2])
	Genes.set_value(_save.collection.find(1).genome, GeneGroups.COLOUR, 0)
	Genes.set_value(_save.collection.find(2).genome, GeneGroups.COLOUR, 31)


func _portraits(root: Node) -> Array:
	return root.find_children("*", "TextureRect", true, false).filter(
		func(node: Node) -> bool: return node is BeastPortrait
	)


func _is_special(portrait: BeastPortrait) -> bool:
	var mesh: MeshInstance3D = portrait.find_children("*", "MeshInstance3D", true, false)[0]
	return mesh.get_surface_override_material(0) is ShaderMaterial


func test_the_portrait_is_rebuilt_only_for_another_beast() -> void:
	var frame := PortraitFrame.new()
	add_child_autofree(frame)
	var first := _save.collection.find(1)
	frame.show_beast(first, true)
	var before := frame.get_portrait()
	assert_false(_is_special(before))
	frame.show_beast(first, true)
	assert_eq(frame.get_portrait(), before)
	frame.show_beast(_save.collection.find(2), true)
	assert_ne(frame.get_portrait(), before, "same species, another beast")
	assert_true(_is_special(frame.get_portrait()))
	assert_false(before.visible, "hidden until it is freed")
	frame.show_species(first.species, true)
	assert_false(_is_special(frame.get_portrait()), "the species in its base colour")
	frame.clear()
	assert_null(frame.get_portrait())
	await wait_process_frames(1)
	assert_eq(_portraits(frame), [])


func test_a_slot_card_shows_the_beast() -> void:
	var card := SlotCard.new()
	card.setup(Color.RED, true, [])
	add_child_autofree(card)
	card.show_member(TeamMember.of_beast(_save.collection.find(1)))
	card.show_member(TeamMember.of_beast(_save.collection.find(2)))
	await wait_process_frames(1)
	assert_eq(_portraits(card).size(), 1)
	assert_true(_is_special(_portraits(card)[0]))


func test_a_roster_tile_shows_the_beast() -> void:
	for id: int in [1, 2]:
		var tile := RosterTile.new()
		add_child_autofree(tile)
		tile.setup_beast(_save.collection.find(id))
		assert_eq(tile.species, _save.collection.find(id).species)
		assert_eq(_portraits(tile).size(), 1)
		assert_eq(_is_special(_portraits(tile)[0]), id == 2)


func test_the_collection_shows_portrait_and_traits() -> void:
	var panel := BeastDetailPanel.new()
	panel.setup(load(BeastActor.STAT_CONFIG_PATH) as StatConfig, load(XpConfig.PATH) as XpConfig)
	add_child_autofree(panel)
	var beast := _save.collection.find(2)
	Genes.set_value(beast.genome, GeneGroups.SIZE, 0)
	panel.show_beast(beast, false)
	assert_eq(panel.get_appearance_text(), "Size 85 % · Special colour")
	assert_eq(_portraits(panel).size(), 1)
	assert_true(_is_special(_portraits(panel)[0]))
	var before: BeastPortrait = _portraits(panel)[0]
	panel.show_beast(beast, false)
	assert_eq(_portraits(panel), [before], "a new name or focus keeps the portrait")
