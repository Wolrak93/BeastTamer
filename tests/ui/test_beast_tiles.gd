extends GutTest
## Tests for collection beasts on RosterTile and SlotCard (Individual beasts spec §8.3).

const GLUT := preload("res://data/species/glutschwinge.tres")


func _beast(nickname: String) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var beast := BeastInstance.create(GLUT, 17, rng, StatConfig.new(), XpConfig.new())
	beast.nickname = nickname
	return beast


func test_a_beast_tile_shows_name_species_and_level() -> void:
	var tile := RosterTile.new()
	add_child_autofree(tile)
	var beast := _beast("Ember")
	tile.setup_beast(beast)
	assert_eq(tile.get_title(), "Ember")
	assert_eq(tile.get_detail(), "Glutschwinge · Level 17")
	assert_same(tile.species, GLUT)
	assert_same(tile.beast, beast)


func test_a_slot_card_shows_the_beast_name() -> void:
	var card := SlotCard.new()
	add_child_autofree(card)
	var types: Array[CreatureTypeData] = []
	card.setup(Color.RED, true, types)
	card.show_member(TeamMember.of_beast(_beast("")))
	assert_eq(card.get_title(), "Glutschwinge", "no nickname: the species name")
	card.show_member(TeamMember.of_beast(_beast("Ember")))
	assert_eq(card.get_title(), "Ember")
