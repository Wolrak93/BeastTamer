class_name Intent
extends RefCounted
## What a beast wants to do next; produced by BeastBrain, executed by the battle layer.

enum Kind {
	IDLE,  ## hold position (face [member target] if set)
	MOVE_TO,  ## walk to [member position] (face [member target] if set)
	ATTACK,  ## basic attack on [member target]
	DODGE,  ## dash to [member position]
}

var kind: Kind = Kind.IDLE
var target: BeastState
var position: Vector3


static func idle(look_at_target: BeastState = null) -> Intent:
	var intent := Intent.new()
	intent.target = look_at_target
	return intent


static func move_to(point: Vector3, look_at_target: BeastState = null) -> Intent:
	var intent := Intent.new()
	intent.kind = Kind.MOVE_TO
	intent.position = point
	intent.target = look_at_target
	return intent


static func attack(attack_target: BeastState) -> Intent:
	var intent := Intent.new()
	intent.kind = Kind.ATTACK
	intent.target = attack_target
	return intent


static func dodge(landing_point: Vector3) -> Intent:
	var intent := Intent.new()
	intent.kind = Kind.DODGE
	intent.position = landing_point
	return intent
