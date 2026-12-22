class_name BeastModel
extends RefCounted
## Builds the 3D model of a beast (Breeding spec §6): the species' model in the beast's size and
## colour. The only place that does, so battle and portraits always look the same.

const SPECIAL_SHADER := preload("res://battle/util/special_colour.gdshader")


## The model of [param species] (it must have a model_scene) with the look [param appearance]
## (null = like the species). It faces +Z, as imported.
static func create(species: BeastSpeciesData, appearance: Appearance = null) -> Node3D:
	var look := appearance if appearance != null else Appearance.new()
	var model := species.model_scene.instantiate() as Node3D
	model.scale = Vector3.ONE * species.model_scale * look.size_scale
	if look.special_colour:
		_recolour(model, species)
	return model


## The look of a beast with [param genome] (null = like its species) under the live GeneticsConfig.
static func appearance_of(genome: Genome) -> Appearance:
	return Appearance.of(genome, load(GeneticsConfig.PATH) as GeneticsConfig)


## Overrides the materials on the mesh nodes; the mesh itself is shared by the whole species.
static func _recolour(model: Node3D, species: BeastSpeciesData) -> void:
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in node.mesh.get_surface_count():
			var source := node.mesh.surface_get_material(surface) as BaseMaterial3D
			if source == null:
				continue
			var material := ShaderMaterial.new()
			material.shader = SPECIAL_SHADER
			material.set_shader_parameter("albedo_texture", source.albedo_texture)
			material.set_shader_parameter("albedo_color", source.albedo_color)
			material.set_shader_parameter("hue_shift", species.special_hue_shift)
			material.set_shader_parameter("saturation", species.special_saturation)
			material.set_shader_parameter("brightness", species.special_brightness)
			node.set_surface_override_material(surface, material)
