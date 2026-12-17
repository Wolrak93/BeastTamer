class_name TargetPriority
extends RefCounted
## Which enemy a beast attacks (design spec §3.2). Persistent order, set by a Commander.
##
## Resolution order: taunt source (if alive) > mode-specific choice > nearest living enemy.

enum Mode { NEAREST, ORDERED, ASSIST_PARTNER }

var mode: Mode = Mode.NEAREST
var ordered: Array[BeastState] = []


func set_nearest() -> void:
	mode = Mode.NEAREST
	ordered.clear()


## "First X, then Y": attacks the first living beast of [param targets].
func set_ordered(targets: Array) -> void:
	mode = Mode.ORDERED
	ordered.assign(targets)


## Attack whatever the nearest living ally is attacking.
func set_assist_partner() -> void:
	mode = Mode.ASSIST_PARTNER
	ordered.clear()


func resolve(perception: Perception) -> BeastState:
	var me := perception.me.state
	var taunter := me.get_taunt_source()
	if taunter != null and taunter.is_alive():
		return taunter

	match mode:
		Mode.ORDERED:
			for target in ordered:
				if target != null and target.is_alive():
					return target
		Mode.ASSIST_PARTNER:
			var partner := perception.nearest_living_ally()
			if partner != null:
				var partner_target := partner.state.current_target
				if partner_target != null and partner_target.is_alive():
					return partner_target

	var nearest := perception.nearest_living_enemy()
	return nearest.state if nearest != null else null
