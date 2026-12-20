class_name Progression
extends RefCounted
## Applies XP to a beast (Individual beasts spec §5.4): the XP grow up to the XP of level 256, then
## BeastInstance.level_up runs once per level reached, each handing out its training point. Never
## lowers a level or XP.


## Credits [param xp] (negative counts as 0) to [param beast] and raises its level to match.
static func award(
	beast: BeastInstance, xp: int, stat_config: StatConfig, xp_config: XpConfig
) -> LevelUpResult:
	var result := LevelUpResult.new(beast.level)
	var cap := XpRules.total_xp(StatFormula.MAX_LEVEL, xp_config)
	var before := beast.xp
	var room := maxi(cap - before, 0)
	beast.xp = before + mini(maxi(xp, 0), room)
	result.xp_gained = beast.xp - before
	var target := XpRules.level_for_xp(beast.xp, xp_config)
	while beast.level < target:
		var outcome := beast.level_up(stat_config)
		if outcome >= 0:
			result.training[outcome] += 1
		elif outcome == BeastInstance.TRAINING_BANKED:
			result.banked += 1
	result.new_level = beast.level
	return result
