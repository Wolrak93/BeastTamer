class_name Appearance
extends RefCounted
## How a beast looks (Breeding spec §6), from its size and colour genes. Outward only: hit areas,
## reach and stats never depend on it.

## Factor on the species' model scale.
var size_scale := 1.0
## Whether the beast has the special colour of its species.
var special_colour := false


## The look of a beast with [param genome]. Without a genome, or without the genes for a trait, the
## beast looks like its species.
static func of(genome: Genome, config: GeneticsConfig) -> Appearance:
	var look := Appearance.new()
	if genome == null:
		return look
	if genome.has_group(GeneGroups.SIZE):
		var share := genome.get_value(GeneGroups.SIZE) / float(StatFormula.MAX_IV)
		look.size_scale = lerpf(config.size_scale_min, config.size_scale_max, share)
	if genome.has_group(GeneGroups.COLOUR):
		look.special_colour = genome.get_value(GeneGroups.COLOUR) >= config.special_colour_min
	return look


## E.g. "Size 104 % · Special colour".
func describe() -> String:
	var text := "Size %d %%" % roundi(size_scale * 100.0)
	return text + " · Special colour" if special_colour else text
