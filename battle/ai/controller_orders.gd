class_name ControllerOrders
extends BattleOrders
## Carries Commander orders into the running battle (BeastAIController / BeastActor).

var _controller: BeastAIController


func _init(controller: BeastAIController) -> void:
	_controller = controller


## Training dummies keep their stance: like every other order, it never reaches them.
func order_stance(beast: BeastState, stance: StanceData) -> bool:
	if beast.species.training_dummy:
		return false
	beast.set_stance(stance)
	return true


## Also ends a running move order, so the beast goes for its new target right away.
func order_target_priority(beast: BeastState, targets: Array[BeastState]) -> bool:
	beast.target_priority.set_ordered(targets)
	_end_move_order(beast)
	return true


func order_assist_partner(beast: BeastState) -> bool:
	beast.target_priority.set_assist_partner()
	_end_move_order(beast)
	return true


func order_ability(beast: BeastState, slot: int, target: BeastState) -> bool:
	var actor := _controller.actor_of(beast)
	if actor == null:
		return false
	var target_actor := _controller.actor_of(target) if target != null else null
	return _controller.order_ability(actor, slot, target_actor)


func order_dodge(beast: BeastState) -> bool:
	var actor := _controller.actor_of(beast)
	return actor != null and _controller.order_dodge(actor)


func order_move(beast: BeastState, position: Vector3) -> bool:
	var actor := _controller.actor_of(beast)
	if actor == null:
		return false
	_controller.order_move(actor, position)
	return true


func _end_move_order(beast: BeastState) -> void:
	var actor := _controller.actor_of(beast)
	if actor != null:
		_controller.clear_manual_order(actor)
