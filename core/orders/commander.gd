class_name Commander
extends RefCounted
## Gives orders to the beasts of one team (design spec §3, §5.2). Shared by the player
## (input) and the enemy trainer (AI), so both play by the same rules. Orders for beasts of
## other teams or for dead beasts are rejected; everything else goes to [BattleOrders].

var team: int
var _orders: BattleOrders


func _init(team_id: int, orders: BattleOrders) -> void:
	team = team_id
	_orders = orders


func can_command(beast: BeastState) -> bool:
	return beast != null and beast.team == team and beast.is_alive()


func set_stance(beast: BeastState, stance: StanceData) -> bool:
	return can_command(beast) and _orders.order_stance(beast, stance)


## "First X, then Y": [param targets] in priority order.
func set_target_priority(beast: BeastState, targets: Array) -> bool:
	if not can_command(beast):
		return false
	var list: Array[BeastState] = []
	list.assign(targets)
	return _orders.order_target_priority(beast, list)


## Makes [param enemy] the top target; the beast falls back to the nearest enemy after it.
func focus_target(beast: BeastState, enemy: BeastState) -> bool:
	if enemy == null or enemy.team == team:
		return false
	return set_target_priority(beast, [enemy])


func assist_partner(beast: BeastState) -> bool:
	return can_command(beast) and _orders.order_assist_partner(beast)


## Special ability [param slot] (0-based) on [param target] (null if it needs none).
func use_ability(beast: BeastState, slot: int, target: BeastState = null) -> bool:
	return can_command(beast) and _orders.order_ability(beast, slot, target)


func dodge_now(beast: BeastState) -> bool:
	return can_command(beast) and _orders.order_dodge(beast)


func move_to(beast: BeastState, position: Vector3) -> bool:
	return can_command(beast) and _orders.order_move(beast, position)
