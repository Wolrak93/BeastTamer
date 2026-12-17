extends GutTest
## Tests for Commander: forwards orders for its own team's beasts to BattleOrders.

const Fx = preload("res://tests/helpers/fixtures.gd")


## Records every order it receives; accepts all of them.
class FakeOrders:
	extends BattleOrders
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


var _orders: FakeOrders
var _commander: Commander
var _mine: BeastState
var _enemy: BeastState


func before_each() -> void:
	_orders = FakeOrders.new()
	_commander = Commander.new(0, _orders)
	_mine = Fx.beast(null, 0)
	_enemy = Fx.beast(null, 1)


func test_forwards_stance_for_own_beast() -> void:
	var stance := Fx.stance(&"evasive")
	assert_true(_commander.set_stance(_mine, stance))
	assert_eq(_orders.calls, [["stance", _mine, stance]])


func test_rejects_orders_for_other_teams_beasts() -> void:
	assert_false(_commander.set_stance(_enemy, Fx.stance(&"evasive")))
	assert_false(_commander.use_ability(_enemy, 0, _mine))
	assert_false(_commander.dodge_now(_enemy))
	assert_false(_commander.move_to(_enemy, Vector3.ZERO))
	assert_false(_commander.focus_target(_enemy, _mine))
	assert_eq(_orders.calls.size(), 0)


func test_focus_target_puts_enemy_first() -> void:
	assert_true(_commander.focus_target(_mine, _enemy))
	var call: Array = _orders.calls[0]
	assert_eq(call[0], "targets")
	assert_eq((call[2] as Array)[0], _enemy)


func test_focus_target_rejects_allies() -> void:
	assert_false(_commander.focus_target(_mine, Fx.beast(null, 0)))


func test_set_target_priority_forwards_list() -> void:
	var second := Fx.beast(null, 1)
	assert_true(_commander.set_target_priority(_mine, [_enemy, second]))
	assert_eq((_orders.calls[0][2] as Array).size(), 2)


func test_assist_partner() -> void:
	assert_true(_commander.assist_partner(_mine))
	assert_eq(_orders.calls, [["assist", _mine]])


func test_use_ability_forwards_slot_and_target() -> void:
	assert_true(_commander.use_ability(_mine, 2, _enemy))
	assert_eq(_orders.calls, [["ability", _mine, 2, _enemy]])


func test_dodge_and_move() -> void:
	assert_true(_commander.dodge_now(_mine))
	assert_true(_commander.move_to(_mine, Vector3(1, 0, 2)))
	assert_eq(_orders.calls, [["dodge", _mine], ["move", _mine, Vector3(1, 0, 2)]])


func test_dead_beasts_cannot_be_ordered() -> void:
	_mine.apply_damage(9999)
	assert_false(_commander.dodge_now(_mine))
	assert_eq(_orders.calls.size(), 0)


func test_base_battle_orders_reject_everything() -> void:
	var commander := Commander.new(0, BattleOrders.new())
	assert_false(commander.dodge_now(_mine))
