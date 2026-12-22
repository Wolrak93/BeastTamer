class_name EggSerializer
extends RefCounted
## Egg ↔ JSON-ready Dictionary (Breeding spec §8.1): "laid_at" and "child", a beast entry without an
## id.


static func to_data(egg: Egg) -> Dictionary:
	var child := BeastSerializer.to_data(egg.child)
	child.erase("id")
	return {"laid_at": egg.laid_at, "child": child}


## The egg stored in [param data], or null when its child cannot be loaded; the caller then keeps the
## entry raw. An egg without a valid time is ready at once. The other parameters are those of
## BeastSerializer.from_data.
static func from_data(
	data: Dictionary,
	species_by_id: Dictionary,
	stat_config: StatConfig,
	xp_config: XpConfig,
	warnings: Array[String],
	rng: RandomNumberGenerator = null,
) -> Egg:
	var raw_child: Variant = data.get("child")
	if not raw_child is Dictionary:
		warnings.append("an egg without a child")
		return null
	var child := BeastSerializer.from_data(
		raw_child, species_by_id, stat_config, xp_config, warnings, rng, false
	)
	if child == null:
		return null
	var laid_at := BeastSerializer.to_int(data.get("laid_at"), -1)
	if laid_at < 0:
		warnings.append("an egg laid at %s is ready at once" % [data.get("laid_at")])
		laid_at = 0
	return Egg.new(child, laid_at)
