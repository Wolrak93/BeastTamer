class_name PortraitFrame
extends Control
## Holds the portrait of one beast or species and rebuilds it only when another one is shown: a
## portrait renders its own small 3D world. Give it a custom_minimum_size.

var _species: BeastSpeciesData
var _beast: BeastInstance
var _portrait: BeastPortrait


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows [param beast] in its own size and colour. [param look_right]: see BeastPortrait.setup.
func show_beast(beast: BeastInstance, look_right: bool) -> void:
	_show(beast.species, beast, look_right)


## Shows [param species] without individual traits.
func show_species(species: BeastSpeciesData, look_right: bool) -> void:
	_show(species, null, look_right)


func clear() -> void:
	_show(null, null, false)


## The shown portrait; null when the frame is empty.
func get_portrait() -> BeastPortrait:
	return _portrait


func _show(species: BeastSpeciesData, beast: BeastInstance, look_right: bool) -> void:
	if species == _species and beast == _beast:
		return
	_species = species
	_beast = beast
	if _portrait != null:
		# Hidden until the queued free: it may stay in the tree for the rest of the frame.
		_portrait.visible = false
		_portrait.queue_free()
		_portrait = null
	if species == null:
		return
	_portrait = BeastPortrait.new()
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var genome := beast.genome if beast != null else null
	_portrait.setup(species, look_right, BeastModel.appearance_of(genome))
	add_child(_portrait)
