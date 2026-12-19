extends GutTest
## Tests for what is drawn on a BeastActor besides its model: HP bar and status visuals.

const Fx = preload("res://tests/helpers/fixtures.gd")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const CACTORO := "res://assets/models/quaternius_ultimate_monsters/Cactoro.gltf"

var _world: Node3D


func before_each() -> void:
	_world = Node3D.new()
	add_child_autofree(_world)


func _spawn(
	team: int = 0,
	at: Vector3 = Vector3.ZERO,
	species: BeastSpeciesData = null,
	stats: StatBlock = null,
) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(species if species else Fx.species(), team, stats)
	_world.add_child(actor)
	actor.position = at
	return actor


func test_shows_no_text_above_beast() -> void:
	var actor := _spawn()
	assert_eq(actor.find_children("*", "Label3D", true, false).size(), 0)


func test_hp_bar_shows_hp_fraction() -> void:
	var actor := _spawn(0, Vector3.ZERO, null, Fx.stats(80))
	var bar := actor.get_node("HpBar") as HpBar3D
	assert_almost_eq(bar.fill, 1.0, 0.001)
	actor.state.apply_damage(30)
	await wait_physics_frames(2)
	assert_almost_eq(bar.fill, 0.625, 0.001)


func test_hp_bar_sits_above_model() -> void:
	var species := Fx.species()
	species.model_scene = load(CACTORO)
	species.model_scale = 0.5
	var actor := _spawn(0, Vector3.ZERO, species)
	var top := MeshBounds.of(actor.get_node("Model")).end.y
	var bar := actor.get_node("HpBar") as HpBar3D
	assert_gt(bar.position.y, top)
	assert_lt(bar.position.y, top + 0.6)


func test_hp_bar_hidden_when_dead() -> void:
	var actor := _spawn()
	actor.state.apply_damage(9999)
	await wait_physics_frames(2)
	assert_false((actor.get_node("HpBar") as HpBar3D).visible)


func test_status_effects_are_shown_on_the_beast() -> void:
	var actor := _spawn()
	for effect: AbilityData.Effect in [
		AbilityData.Effect.SHIELD,
		AbilityData.Effect.BUFF,
		AbilityData.Effect.IMMOBILIZE,
		AbilityData.Effect.TAUNT,
		AbilityData.Effect.SLOW,
		AbilityData.Effect.WEAKEN,
	]:
		assert_false(actor.is_status_shown(effect))
		actor.state.add_status(effect, 0.2, 0.3)
		await wait_physics_frames(2)
		assert_true(actor.is_status_shown(effect), "shown: %d" % effect)
	await wait_seconds(0.3)
	assert_false(actor.is_status_shown(AbilityData.Effect.SHIELD), "hidden when expired")


func test_selection_and_hover_markers() -> void:
	var actor := _spawn()
	assert_false(actor.is_selected())
	assert_false(actor.is_hovered())
	actor.set_selected(true)
	actor.set_hovered(true)
	assert_true(actor.is_selected())
	assert_true(actor.is_hovered())
	assert_true((actor.get_node("SelectionRing") as Node3D).visible)
	assert_true((actor.get_node("HoverRing") as Node3D).visible)
	actor.set_selected(false)
	assert_false((actor.get_node("SelectionRing") as Node3D).visible)


func test_markers_hidden_when_dead() -> void:
	var actor := _spawn()
	actor.set_selected(true)
	actor.state.apply_damage(9999)
	await wait_physics_frames(2)
	assert_false((actor.get_node("SelectionRing") as Node3D).visible)


func test_target_marker_floats_above_the_hp_bar() -> void:
	var actor := _spawn(1)
	assert_false(actor.is_targeted())
	actor.set_targeted(true)
	assert_true(actor.is_targeted())
	var marker := actor.get_node("TargetMarker") as Node3D
	assert_true(marker.visible)
	assert_gt(marker.position.y, (actor.get_node("HpBar") as Node3D).position.y)
	actor.set_targeted(false)
	assert_false(marker.visible)


func test_target_marker_hidden_when_dead() -> void:
	var actor := _spawn(1)
	actor.set_targeted(true)
	actor.state.apply_damage(9999)
	await wait_physics_frames(2)
	assert_false((actor.get_node("TargetMarker") as Node3D).visible)


func test_heal_flashes_briefly() -> void:
	var actor := _spawn()
	assert_false(actor.is_status_shown(AbilityData.Effect.HEAL))
	actor.flash_heal()
	await wait_physics_frames(2)
	assert_true(actor.is_status_shown(AbilityData.Effect.HEAL))
	await wait_seconds(BeastActor.HEAL_FLASH_TIME + 0.2)
	assert_false(actor.is_status_shown(AbilityData.Effect.HEAL))


func test_heal_flash_hidden_when_dead() -> void:
	var actor := _spawn()
	actor.state.apply_damage(9999)
	await wait_physics_frames(2)
	actor.flash_heal()
	await wait_physics_frames(2)
	assert_false(actor.is_status_shown(AbilityData.Effect.HEAL))
