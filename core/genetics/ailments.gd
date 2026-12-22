class_name Ailments
extends RefCounted
## The hereditary ailments (Breeding spec §5): one per stat, caused by its defective genes.

const _NAMES := {
	Stat.Type.HP: "Weak Heart",
	Stat.Type.STRENGTH: "Brittle Muscles",
	Stat.Type.TOUGHNESS: "Thin Hide",
	Stat.Type.PRECISION: "Clouded Eyes",
	Stat.Type.AGILITY: "Stiff Joints",
	Stat.Type.WILLPOWER: "Faint Mind",
	Stat.Type.RESOLVE: "Frail Spirit",
	Stat.Type.SPEED: "Lame Leg",
	Stat.Type.REFLEX: "Dull Nerves",
}


## The ailment of [param stat] (a Stat.Type), or "" if unknown.
static func display_name(stat: int) -> String:
	return _NAMES.get(stat, "")


## One line per ailment, e.g. "Stiff Joints: Agility −10 %". [param defects]: defective genes per
## stat, in Stat.Type order (BeastInstance.get_defects).
static func describe(defects: Array[int], config: StatConfig) -> Array[String]:
	var lines: Array[String] = []
	for stat in defects.size():
		if defects[stat] > 0:
			var percent := roundi(config.ailment_penalty * defects[stat] * 100.0)
			lines.append("%s: %s −%d %%" % [display_name(stat), Stat.display_name(stat), percent])
	return lines
