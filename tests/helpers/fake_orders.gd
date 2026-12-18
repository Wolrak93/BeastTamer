extends BattleOrders
## Records every order it receives; accepts all of them.
## Use via: const FakeOrders = preload("res://tests/helpers/fake_orders.gd")
var calls: Array = []


func order_stance(beast: BeastState, stance: StanceData) -> bool:
	calls.append(["stance", beast, stance])
	return true


func order_target_priority(beast: BeastState, targets: Array[BeastState]) -> bool:
	calls.append(["targets", beast, targets])
	return true


func order_assist_partner(beast: BeastState) -> bool:
	calls.append(["assist", beast])
	return true


func order_ability(beast: BeastState, slot: int, target: BeastState) -> bool:
	calls.append(["ability", beast, slot, target])
	return true


func order_dodge(beast: BeastState) -> bool:
	calls.append(["dodge", beast])
	return true


func order_move(beast: BeastState, position: Vector3) -> bool:
	calls.append(["move", beast, position])
	return true
