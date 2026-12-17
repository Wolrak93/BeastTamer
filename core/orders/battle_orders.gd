class_name BattleOrders
extends RefCounted
## What a battle accepts as orders (design spec §5.2). The battle layer implements it;
## Commanders call it. Every method returns whether the order was accepted.
## This base class accepts nothing.


func order_stance(_beast: BeastState, _stance: StanceData) -> bool:
	return false


func order_target_priority(_beast: BeastState, _targets: Array[BeastState]) -> bool:
	return false


func order_assist_partner(_beast: BeastState) -> bool:
	return false


func order_ability(_beast: BeastState, _slot: int, _target: BeastState) -> bool:
	return false


func order_dodge(_beast: BeastState) -> bool:
	return false


func order_move(_beast: BeastState, _position: Vector3) -> bool:
	return false
