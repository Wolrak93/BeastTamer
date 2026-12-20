class_name LevelUpResult
extends RefCounted
## What Progression.award did to one beast (Individual beasts spec §5.4), for the battle result
## panel.

var old_level: int
var new_level: int
## XP actually credited: less than awarded when the beast reached the XP of level 256.
var xp_gained := 0
## Training points handed out, one count per Stat.Type.
var training: Array[int] = []
## Training points that went to the banked points (the focus stat was full).
var banked := 0


func _init(level: int = 1) -> void:
	old_level = level
	new_level = level
	training.resize(Stat.Type.size())
	training.fill(0)


func get_levels_gained() -> int:
	return new_level - old_level


## The level-up line of the result panel: "Level 7 → 9, +2 training (Strength)", with the stats
## listed with their points when there are several, and ", +1 banked" for banked points; "" when
## no level was gained.
func get_summary() -> String:
	if get_levels_gained() <= 0:
		return ""
	var parts: Array[String] = ["Level %d → %d" % [old_level, new_level]]
	var trained: Array[int] = []
	var points := 0
	for stat in Stat.all():
		if training[stat] > 0:
			trained.append(stat)
			points += training[stat]
	if points > 0:
		var names := PackedStringArray()
		for stat in trained:
			var label := Stat.display_name(stat)
			names.append(label if trained.size() == 1 else "%s %d" % [label, training[stat]])
		parts.append("+%d training (%s)" % [points, ", ".join(names)])
	if banked > 0:
		parts.append("+%d banked" % banked)
	return ", ".join(parts)
