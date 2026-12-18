extends GutTest
## Tests for TrainerOrder: each kind is carried out through the trainer's Commander.

const Fx = preload("res://tests/helpers/fixtures.gd")
const FakeOrders = preload("res://tests/helpers/fake_orders.gd")

var _orders: FakeOrders
var _commander: Commander
var _mine: BeastState
var _enemy: BeastState


func before_each() -> void:
	_orders = FakeOrders.new()
	_commander = Commander.new(1, _orders)
	_mine = Fx.beast(null, 1)
	_enemy = Fx.beast(null, 0)


func test_stance_order_sets_stance() -> void:
	var stance := Fx.stance(&"evasive")
	assert_true(TrainerOrder.stance_change(_mine, stance).execute(_commander))
	assert_eq(_orders.calls, [["stance", _mine, stance]])


func test_focus_order_sets_target_priority() -> void:
	assert_true(TrainerOrder.focus(_mine, _enemy).execute(_commander))
	assert_eq(_orders.calls, [["targets", _mine, [_enemy] as Array[BeastState]]])


func test_ability_order_uses_slot_on_target() -> void:
	assert_true(TrainerOrder.ability(_mine, 2, _enemy).execute(_commander))
	assert_eq(_orders.calls, [["ability", _mine, 2, _enemy]])


func test_dodge_order_dodges() -> void:
	assert_true(TrainerOrder.dodge(_mine).execute(_commander))
	assert_eq(_orders.calls, [["dodge", _mine]])


func test_order_for_a_beast_that_died_meanwhile_is_rejected() -> void:
	var order := TrainerOrder.dodge(_mine)
	_mine.apply_damage(9999)
	assert_false(order.execute(_commander))
	assert_eq(_orders.calls, [])
