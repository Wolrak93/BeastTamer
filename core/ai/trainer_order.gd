class_name TrainerOrder
extends RefCounted
## One order decided by a TrainerBrain. It is carried out later (after the trainer's
## reaction delay) through the same Commander the player uses, so it is checked again
## at that moment (e.g. the beast may have died meanwhile).

enum Kind { STANCE, FOCUS_TARGET, ABILITY, DODGE }

var kind: Kind
var beast: BeastState
var stance: StanceData
var target: BeastState
var slot: int = -1


static func stance_change(who: BeastState, new_stance: StanceData) -> TrainerOrder:
	var order := _make(Kind.STANCE, who)
	order.stance = new_stance
	return order


static func focus(who: BeastState, enemy: BeastState) -> TrainerOrder:
	var order := _make(Kind.FOCUS_TARGET, who)
	order.target = enemy
	return order


## Special [param ability_slot] on [param enemy] (null for abilities without a target).
static func ability(who: BeastState, ability_slot: int, enemy: BeastState) -> TrainerOrder:
	var order := _make(Kind.ABILITY, who)
	order.slot = ability_slot
	order.target = enemy
	return order


static func dodge(who: BeastState) -> TrainerOrder:
	return _make(Kind.DODGE, who)


static func _make(order_kind: Kind, who: BeastState) -> TrainerOrder:
	var order := TrainerOrder.new()
	order.kind = order_kind
	order.beast = who
	return order


func execute(commander: Commander) -> bool:
	match kind:
		Kind.STANCE:
			return commander.set_stance(beast, stance)
		Kind.FOCUS_TARGET:
			return commander.focus_target(beast, target)
		Kind.ABILITY:
			return commander.use_ability(beast, slot, target)
		Kind.DODGE:
			return commander.dodge_now(beast)
	return false
