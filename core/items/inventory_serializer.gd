class_name InventorySerializer
extends RefCounted
## Inventory ↔ the save entries "coins" and "seals" (Obtaining beasts spec §7).


static func to_data(inventory: Inventory) -> Dictionary:
	var seals := {}
	var counts := inventory.get_seals()
	for id: StringName in counts:
		seals[String(id)] = counts[id]
	return {"coins": inventory.get_coins(), "seals": seals}


## The inventory in the save [param data]. Bad values count as 0 and add a line to
## [param warnings].
static func from_data(data: Dictionary, warnings: Array[String]) -> Inventory:
	var coins := _count(data.get("coins"), "the coins", warnings)
	var seals := {}
	var raw: Variant = data.get("seals")
	if raw is Dictionary:
		for id: Variant in raw:
			seals[StringName(str(id))] = _count(raw[id], "the number of %s seals" % id, warnings)
	else:
		warnings.append("the seals are not a dictionary")
	return Inventory.new(coins, seals)


static func _count(raw: Variant, what: String, warnings: Array[String]) -> int:
	var count := maxi(BeastSerializer.to_int(raw, 0), 0)
	if not (raw is int or raw is float) or float(raw) != count:
		warnings.append("%s should be a whole number from 0 on, not %s" % [what, raw])
	return count
