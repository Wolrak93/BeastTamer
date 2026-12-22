extends GutTest
## Tests for BeastModel and the looks of BeastActor and BeastPortrait (Breeding spec §6).

const Fx = preload("res://tests/helpers/fixtures.gd")
const ACTOR_SCENE := preload("res://battle/beast_actor/beast_actor.tscn")
const CACTORO := "res://assets/models/quaternius_ultimate_monsters/Cactoro.gltf"


func _species() -> BeastSpeciesData:
	var species := Fx.species()
	species.model_scene = load(CACTORO)
	species.model_scale = 0.5
	species.special_hue_shift = 0.3
	species.special_saturation = 2.0
	species.special_brightness = 1.5
	return species


func _look(size_scale: float, special: bool = false) -> Appearance:
	var look := Appearance.new()
	look.size_scale = size_scale
	look.special_colour = special
	return look


## The override materials of every surface below [param root].
func _overrides(root: Node) -> Array:
	var materials := []
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			materials.append(mesh.get_surface_override_material(surface))
	return materials


func _actor(look: Appearance) -> BeastActor:
	var actor: BeastActor = ACTOR_SCENE.instantiate()
	actor.setup(_species(), 0, null, look)
	add_child_autofree(actor)
	return actor


func _portrait(look: Appearance) -> BeastPortrait:
	var portrait := BeastPortrait.new()
	portrait.setup(_species(), true, look)
	add_child_autofree(portrait)
	return portrait


func test_the_scale_is_species_times_beast() -> void:
	var model: Node3D = autofree(BeastModel.create(_species(), _look(1.1)))
	assert_almost_eq(model.scale, Vector3.ONE * 0.55, Vector3.ONE * 0.001)
	var plain: Node3D = autofree(BeastModel.create(_species()))
	assert_almost_eq(plain.scale, Vector3.ONE * 0.5, Vector3.ONE * 0.001)


func test_the_base_colour_keeps_the_imported_material() -> void:
	var overrides := _overrides(autofree(BeastModel.create(_species(), _look(1.0))))
	assert_gt(overrides.size(), 0)
	for material: Variant in overrides:
		assert_null(material)


func test_the_special_colour_recolours_every_surface() -> void:
	var overrides := _overrides(autofree(BeastModel.create(_species(), _look(1.0, true))))
	assert_gt(overrides.size(), 0)
	for material: ShaderMaterial in overrides:
		assert_not_null(material)
		assert_not_null(material.get_shader_parameter("albedo_texture"))
		assert_almost_eq(float(material.get_shader_parameter("hue_shift")), 0.3, 0.001)
		assert_almost_eq(float(material.get_shader_parameter("saturation")), 2.0, 0.001)
		assert_almost_eq(float(material.get_shader_parameter("brightness")), 1.5, 0.001)


## The imported mesh is shared by all beasts of a species.
func test_a_special_beast_does_not_recolour_the_others() -> void:
	autofree(BeastModel.create(_species(), _look(1.0, true)))
	for material: Variant in _overrides(autofree(BeastModel.create(_species()))):
		assert_null(material)


func test_the_look_of_a_genome_uses_the_live_config() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var genome := Genome.random(rng)
	var expected := Appearance.of(genome, load(GeneticsConfig.PATH) as GeneticsConfig)
	assert_eq(BeastModel.appearance_of(genome).size_scale, expected.size_scale)
	assert_eq(BeastModel.appearance_of(null).size_scale, 1.0)


func test_an_actor_shows_its_look() -> void:
	var actor := _actor(_look(1.15, true))
	var model := actor.get_node("Model").get_child(0) as Node3D
	assert_almost_eq(model.scale, Vector3.ONE * 0.575, Vector3.ONE * 0.001)
	assert_true(_overrides(model)[0] is ShaderMaterial)


func test_only_the_model_and_the_hp_bar_follow_the_size() -> void:
	var small := _actor(_look(0.85))
	var large := _actor(_look(1.15))
	assert_gt(
		(large.get_node("HpBar") as Node3D).position.y,
		(small.get_node("HpBar") as Node3D).position.y
	)
	for actor: BeastActor in [small, large]:
		assert_eq(actor.scale, Vector3.ONE)
		var capsule := (actor.get_node("CollisionShape3D") as CollisionShape3D).shape
		assert_almost_eq((capsule as CapsuleShape3D).height, 1.6, 0.0001)
		assert_eq((capsule as CapsuleShape3D).radius, 0.5)
		assert_eq((actor.get_node("TeamRing") as Node3D).scale, Vector3.ONE)


## Same camera, larger model: the size shows in the portrait.
func test_a_portrait_shows_size_and_colour() -> void:
	var small := _portrait(_look(0.85))
	var large := _portrait(_look(1.15, true))
	var cameras := []
	var scales := []
	for portrait: BeastPortrait in [small, large]:
		var camera: Camera3D = portrait.find_children("*", "Camera3D", true, false)[0]
		cameras.append(camera.transform)
		scales.append((portrait.get_child(0).get_child(0) as Node3D).scale.x)
	assert_eq(cameras[0], cameras[1])
	assert_almost_eq(float(scales[1]) / float(scales[0]), 1.15 / 0.85, 0.001)
	assert_null(_overrides(small)[0])
	assert_true(_overrides(large)[0] is ShaderMaterial)
