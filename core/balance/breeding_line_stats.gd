class_name BreedingLineStats
extends RefCounted
## Averages per generation over many breeding lines (BreedingLine.run): IVs, defects, and what both
## mean for the finished stats.

var _config: StatConfig
var _level: int
var _wanted: Array[int]
var _lines := 0
# One total over all lines per generation.
var _iv_sums: Array[int] = []
var _wanted_sums: Array[int] = []
var _defective: Array[int] = []
var _ailments: Array[int] = []
var _broken: Array[int] = []
var _strength: Array[float] = []


## [param level]: the level at which [method get_strength] compares the stats. [param wanted]: the
## stats that [method get_wanted_iv] looks at (BreedingLine.wanted); empty = all nine.
func _init(config: StatConfig, level: int, wanted: Array[int] = []) -> void:
	_config = config
	_level = level
	_wanted = wanted if not wanted.is_empty() else Stat.all()


## Adds one line; every line must have the same number of generations.
func record(line: Array[Genome]) -> void:
	if _lines == 0:
		for totals: Array in [_iv_sums, _wanted_sums, _defective, _ailments, _broken, _strength]:
			totals.resize(line.size())
			totals.fill(0)
	assert(line.size() == _iv_sums.size(), "Every line needs the same number of generations")
	_lines += 1
	for generation in line.size():
		var genome := line[generation]
		_iv_sums[generation] += BreedingLine.iv_sum(genome)
		_wanted_sums[generation] += BreedingLine.iv_sum(genome, _wanted)
		for count in genome.get_stat_defects():
			_defective[generation] += count
			_ailments[generation] += 1 if count > 0 else 0
		_broken[generation] += _broken_alleles(genome)
		_strength[generation] += _strength_of(genome)


## The number of recorded generations, including the founder.
func get_generations() -> int:
	return _iv_sums.size()


## The average IV of one stat.
func get_iv(generation: int) -> float:
	return float(_iv_sums[generation]) / (_lines * Stat.Type.size())


## The average IV of one wanted stat.
func get_wanted_iv(generation: int) -> float:
	return float(_wanted_sums[generation]) / (_lines * _wanted.size())


## Defective stat genes per beast (of 36).
func get_defective_genes(generation: int) -> float:
	return float(_defective[generation]) / _lines


## Stats with an ailment per beast (of 9).
func get_ailments(generation: int) -> float:
	return float(_ailments[generation]) / _lines


## The share of broken alleles among all alleles of the stat genes, hidden ones included.
func get_broken_share(generation: int) -> float:
	var alleles := Stat.Type.size() * GeneGroups.STAT_GENES * 2
	return float(_broken[generation]) / (_lines * alleles)


## The stats of an average species (StatConfig.reference_base, no training) with these genomes,
## averaged over the nine stats; 1.0 = the same with IV StatConfig.iv_placeholder and no ailment.
func get_strength(generation: int) -> float:
	return _strength[generation] / _lines


## A table with one row for each of [param generations] that was recorded.
func report(generations: Array) -> String:
	var lines: Array[String] = [
		(
			"%4s %6s %10s %10s %9s %9s %11s"
			% ["Gen", "IV", "Wanted IV", "Defective", "Ailments", "Broken %", "Strength %"]
		)
	]
	for generation: int in generations:
		if generation < get_generations():
			var row := [
				generation,
				get_iv(generation),
				get_wanted_iv(generation),
				get_defective_genes(generation),
				get_ailments(generation),
				get_broken_share(generation) * 100.0,
				get_strength(generation) * 100.0,
			]
			lines.append("%4d %6.1f %10.1f %10.2f %9.2f %9.1f %11.1f" % row)
	return "\n".join(lines)


static func _broken_alleles(genome: Genome) -> int:
	var count := 0
	for stat in Stat.all():
		for gene in genome.get_group(GeneGroups.stat_group(stat)):
			count += int(gene.active.broken) + int(gene.recessive.broken)
	return count


func _strength_of(genome: Genome) -> float:
	var ivs := genome.get_ivs()
	var defects := genome.get_stat_defects()
	var total := 0.0
	for stat in Stat.all():
		var value := StatFormula.weakened(_stat_value(stat, ivs[stat]), defects[stat], _config)
		total += float(value) / _stat_value(stat, _config.iv_placeholder)
	return total / Stat.Type.size()


func _stat_value(stat: int, iv: int) -> int:
	if stat == Stat.Type.HP:
		return StatFormula.hp(_config.reference_base, iv, 0, _level)
	return StatFormula.stat(_config.reference_base, iv, 0, _level)
