extends GutTest
## Tests for BattleHud / BeastCard: one card per beast, team 0 left, other team right.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const CACTORO := "res://assets/models/quaternius_ultimate_monsters/Cactoro.gltf"

var _world: Node3D


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)


func _actor(team: int, species: BeastSpeciesData = null, stats: StatBlock = null) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(species if species else Fx.species(), team, stats)
	_world.add_child(actor)
	return actor


func _hud(actors: Array) -> BattleHud:
	var hud := BattleHud.new()
	add_child_autofree(hud)
	hud.setup(actors)
	return hud


func test_teams_go_to_left_and_right_panels() -> void:
	var hud := _hud([_actor(0), _actor(1), _actor(0), _actor(1), _actor(0)])
	assert_eq(hud.get_cards(0).size(), 3)
	assert_eq(hud.get_cards(1).size(), 2)
	await wait_process_frames(2)
	# Headless test windows can be tiny, so check edge alignment instead of screen halves.
	var width := hud.get_viewport().get_visible_rect().size.x
	var left := hud.get_cards(0)[0].get_global_rect()
	var right := hud.get_cards(1)[0].get_global_rect()
	assert_almost_eq(left.position.x, BattleHud.EDGE_MARGIN, 1.0, "hugs the left edge")
	assert_almost_eq(right.end.x, width - BattleHud.EDGE_MARGIN, 1.0, "hugs the right edge")


func test_right_team_cards_are_mirrored() -> void:
	var hud := _hud([_actor(0), _actor(1)])
	assert_false(hud.get_cards(0)[0].mirrored)
	assert_true(hud.get_cards(1)[0].mirrored)


func test_card_shows_name_and_hp() -> void:
	var hud := _hud([_actor(0, null, Fx.stats(80))])
	var card := hud.get_cards(0)[0]
	assert_eq(card.get_display_name(), "Test Beast")
	assert_eq(card.get_hp_text(), "80 / 80")
	assert_almost_eq(card.get_hp_fraction(), 1.0, 0.001)


func test_card_follows_damage() -> void:
	var actor := _actor(0, null, Fx.stats(80))
	var card := _hud([actor]).get_cards(0)[0]
	actor.state.apply_damage(30)
	await wait_process_frames(2)
	assert_eq(card.get_hp_text(), "50 / 80")
	assert_almost_eq(card.get_hp_fraction(), 0.625, 0.001)


func test_card_marks_dead_beast() -> void:
	var actor := _actor(1)
	var card := _hud([actor]).get_cards(1)[0]
	assert_false(card.is_shown_dead())
	actor.state.apply_damage(9999)
	await wait_process_frames(2)
	assert_true(card.is_shown_dead())


func test_portrait_renders_model() -> void:
	var species := Fx.species()
	species.model_scene = load(CACTORO)
	var card := _hud([_actor(0, species)]).get_cards(0)[0]
	assert_true(card.portrait.has_model())
	assert_not_null(card.portrait.texture)


func test_portrait_falls_back_to_initial_without_model() -> void:
	var card := _hud([_actor(0)]).get_cards(0)[0]
	assert_false(card.portrait.has_model())
	assert_eq(card.portrait.get_initial(), "T")


func test_selected_beast_card_is_highlighted() -> void:
	var first := _actor(0)
	var second := _actor(0)
	var hud := _hud([first, second])
	hud.set_selected(second)
	assert_false(hud.get_cards(0)[0].is_highlighted())
	assert_true(hud.get_cards(0)[1].is_highlighted())


func test_card_shows_stance() -> void:
	var actor := _actor(0)
	var card := _hud([actor]).get_cards(0)[0]
	assert_eq(card.get_stance_text(), "Balanced")
	actor.state.set_stance(Fx.stance(&"keep_distance"))
	await wait_process_frames(2)
	assert_eq(card.get_stance_text(), "Keep Distance")
