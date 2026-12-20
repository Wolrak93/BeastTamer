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
