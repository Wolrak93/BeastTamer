# Breeding Balancing Implementation Plan (Cycle 3.3, item 6)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Measure what breeding does over many generations and what ailments and bred IVs are worth in battle, and
log the results in `docs/balance.md`.

**Architecture:** `BreedingLine` breeds one line of genomes with the real `Inheritance` code; `BreedingLineStats`
averages many lines per generation. `tools/breeding_sim.gd` prints one table per way of breeding, without battles.
For battles, `GenomeSource` says where the genomes of a team come from (random, wild, bred), and
`tools/balance_sim.gd` can give each team its own source. `TeamLead` counts how often a team with an advantage
wins; `IvLead` and the new `DefectLead` build on it.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit, PowerShell.

**Spec:** `docs/superpowers/specs/2026-12-22-breeding-design.md` §4.4, §5, §10 item 6, §11 ("Simulation").
Also answers the open point of `docs/balance.md` (2026-12-22, Progression): what bred beasts gain from high IVs.

---

## Conventions for every task

- Branch: `feature/breeding-balancing`, created from `development`.
- One test script: `./scripts/test.ps1 -gselect=<script name>`; all: `./scripts/test.ps1`. GUT exits with 0
  even when a test script does not load: always check the number of tests, too.
- Lint: `./scripts/lint.ps1` (`-Fix` formats). Lines up to 100 characters, at most 20 public methods per file.
- TDD; LF (`.ps1`: CRLF), tabs, UTF-8; commit messages end with
  `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. No push, no merge. Never stage
  `Tribal_Atlas_Monsters.png.import`.

## Design decisions (made while planning)

- **This branch measures only.** No balancing value changes. If a value looks wrong, the log names the levers and
  the user decides, as in the progression pass.
- **Two numbers describe a way of breeding:** `litter` (children per generation) and `fresh_every` (a new wild
  mate every n generations; 0 = never, 1 = always). This covers all three lines of the spec and the mix of them.
- **Selection by IV:** the keeper picks by the sum of the nine IVs. A defective gene counts 0 there, so the choice
  also avoids ailments, as a player would. Among siblings one half of a litter is female and the other male, and
  the best of each half pair up. The smallest litter (2 for siblings, 1 for fresh mates) means no selection.
- **Founders and fresh mates are wild beasts**, the way they will come from sub-project 4.
- **Stat strength** sums up IVs and ailments in one number: the average over the nine stats of an average beast
  (base 100, no training), as a share of the same beast with IV 15 and no ailment.
- **Added while implementing:** `BreedingLine.wanted` (select by the IVs of some stats only), because a player
  aims at the main stats of a species and selection by all nine IVs moves none of them far. The simulation has
  three more tables for it, `--way` picks one table so that they can run in parallel, and `GenomeSource`
  selects by the highest base stats of the species. The source `perfect` (IV 31, no defect) gives the upper
  limit that the progression pass asked for.
- **`-RandomGenomes` stays** as the short form of `-Genomes random`.

## File map

| File | Change |
|---|---|
| `core/balance/breeding_line.gd` | **new**: `BreedingLine` |
| `core/balance/breeding_line_stats.gd` | **new**: `BreedingLineStats` |
| `tools/breeding_sim.gd`, `scripts/breeding.ps1` | **new**: the simulation |
| `core/balance/team_lead.gd` | **new**: `TeamLead`, taken out of `IvLead` |
| `core/balance/iv_lead.gd`, `balance_stats.gd` | use `TeamLead` |
| `core/balance/defect_lead.gd`, `genome_source.gd` | **new** |
| `tools/balance_sim.gd`, `scripts/balance.ps1` | `-Genomes`, `-Generations`, `-Litter`, `-FreshEvery` |
| `tests/unit/genetics/test_breeding_lines.gd` | uses `BreedingLine` |
| `docs/balance.md`, `CLAUDE.md` | results, commands |

---

### Task 1: Breeding lines

- [ ] **Step 1: Failing tests**

`tests/unit/balance/test_breeding_line.gd`:

```gdscript
extends GutTest
## Tests for BreedingLine: generations, selection and fresh mates (Breeding spec §10 item 6).

const LINES := 25
const GENERATIONS := 6

var _genetics: GeneticsConfig
var _rng: RandomNumberGenerator


func before_each() -> void:
	_genetics = GeneticsConfig.new()
	_rng = RandomNumberGenerator.new()
	_rng.seed = 2026


func _average_of_last(line: BreedingLine, value: Callable) -> float:
	var total := 0.0
	for i in LINES:
		total += value.call(line.run(GENERATIONS, _genetics, _rng).back())
	return total / LINES


func _iv_sum(genome: Genome) -> int:
	return BreedingLine.iv_sum(genome)


func _defects(genome: Genome) -> int:
	return genome.get_stat_defects().reduce(func(sum: int, n: int) -> int: return sum + n, 0)


func test_returns_the_founder_and_one_genome_per_generation() -> void:
	var genomes := BreedingLine.new().run(3, _genetics, _rng)
	assert_eq(genomes.size(), 4)
	for genome in genomes:
		assert_eq(genome.get_group_ids().size(), GeneGroups.layout().size())


func test_no_generations_gives_the_founder_only() -> void:
	assert_eq(BreedingLine.new().run(0, _genetics, _rng).size(), 1)


func test_iv_sum_adds_the_nine_stats_only() -> void:
	var genome := Genome.random(_rng)
	var total := 0
	for iv in genome.get_ivs():
		total += iv
	assert_eq(BreedingLine.iv_sum(genome), total)


func test_the_same_seed_gives_the_same_line() -> void:
	var first := BreedingLine.new(4).run(3, _genetics, _rng)
	_rng.seed = 2026
	var second := BreedingLine.new(4).run(3, _genetics, _rng)
	assert_eq(first.back().get_ivs(), second.back().get_ivs())


func test_selection_raises_the_ivs() -> void:
	var plain := _average_of_last(BreedingLine.new(2), _iv_sum)
	var selected := _average_of_last(BreedingLine.new(8), _iv_sum)
	assert_gt(selected, plain + 20.0)


func test_a_fresh_mate_now_and_then_keeps_defects_low() -> void:
	var siblings := _average_of_last(BreedingLine.new(2), _defects)
	var mixed := _average_of_last(BreedingLine.new(2, 3), _defects)
	assert_lt(mixed, siblings)


func test_without_mutation_and_defects_a_line_stays_healthy() -> void:
	_genetics.mutation_chance = 0.0
	_genetics.wild_broken_chance = 0.0
	assert_eq(_average_of_last(BreedingLine.new(2), _defects), 0.0)
```

`tests/unit/genetics/test_breeding_lines.gd`:

```gdscript
extends GutTest
## Reproduces the defect rates of the Breeding spec §4.4 with the real genome code: defects meet in
## a line of siblings and stay hidden with fresh mates.

const LINES := 80
const GENERATIONS := 8


## Average number of defective stat genes after GENERATIONS.
func _average_defects(line: BreedingLine) -> float:
	var config := GeneticsConfig.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var total := 0
	for i in LINES:
		for count in line.run(GENERATIONS, config, rng).back().get_stat_defects():
			total += count
	return float(total) / LINES


func test_siblings_collect_defects() -> void:
	assert_between(_average_defects(BreedingLine.new(2, 0)), 1.8, 3.6, "spec table: 2.7")


func test_fresh_mates_keep_defects_hidden() -> void:
	assert_lt(_average_defects(BreedingLine.new(1, 1)), 0.5, "spec table: 0.2")
```

- [ ] **Step 2: Implement**

`core/balance/breeding_line.gd`:

```gdscript
class_name BreedingLine
extends RefCounted
## One line of descent for balance measurements (Breeding spec §10 item 6), bred with the real
## Inheritance code. Works on genomes only: species, sex and eggs do not matter here.
##
## Every generation the pair has [member litter] children, and the best ones by IV breed on. A
## defective gene counts 0 in the IV, so this choice also avoids ailments, as a player would.

## Children per generation: at least 2 when siblings pair up, else at least 1.
var litter: int
## Every n-th generation breeds with a new wild beast instead of a sibling; 0 = never, 1 = always.
var fresh_every: int


## The defaults are brother and sister without any selection.
func _init(litter_size: int = 2, fresh_mate_every: int = 0) -> void:
	assert(litter_size >= (1 if fresh_mate_every == 1 else 2), "Siblings need a litter of 2")
	assert(fresh_mate_every >= 0, "fresh_every must not be negative")
	litter = litter_size
	fresh_every = fresh_mate_every


## The genome that carries the line on in each generation; index 0 is the wild founder. With a
## sibling as the next mate, one half of the litter is female and the other male, and the best of
## each half pair up: the result is the best daughter. With a fresh mate it is the best child.
func run(
	generations: int, genetics: GeneticsConfig, rng: RandomNumberGenerator
) -> Array[Genome]:
	var keeper := _wild(genetics, rng)
	var mate := _wild(genetics, rng)
	var kept: Array[Genome] = [keeper]
	for generation in range(1, generations + 1):
		var children: Array[Genome] = []
		for i in litter:
			children.append(Inheritance.child_genome(keeper, mate, genetics, rng))
		if fresh_every > 0 and generation % fresh_every == 0:
			keeper = _best(children)
			mate = _wild(genetics, rng)
		else:
			var daughters := ceili(litter / 2.0)
			keeper = _best(children.slice(0, daughters))
			mate = _best(children.slice(daughters))
		kept.append(keeper)
	return kept


## The sum of the nine IVs of [param genome].
static func iv_sum(genome: Genome) -> int:
	var total := 0
	for iv in genome.get_ivs():
		total += iv
	return total


static func _best(genomes: Array[Genome]) -> Genome:
	var best := genomes[0]
	var best_sum := iv_sum(best)
	for i in range(1, genomes.size()):
		var sum := iv_sum(genomes[i])
		if sum > best_sum:
			best = genomes[i]
			best_sum = sum
	return best


static func _wild(genetics: GeneticsConfig, rng: RandomNumberGenerator) -> Genome:
	return Genome.random(rng, {}, genetics.wild_broken_chance)
```

- [ ] **Step 3: Tests pass; commit** `feat: breed lines of genomes for balance measurements`

---

### Task 2: The simulation

- [ ] **Step 1: Failing tests**

`tests/unit/balance/test_breeding_line_stats.gd`:

```gdscript
extends GutTest
## Tests for BreedingLineStats: averages per generation over many breeding lines.

const Genes = preload("res://tests/helpers/genes.gd")
const LEVEL := 128

var _stats: BreedingLineStats
var _config: StatConfig


func before_each() -> void:
	_config = StatConfig.new()
	_stats = BreedingLineStats.new(_config, LEVEL)


## A beast whose nine IVs are all [param iv], without broken alleles.
func _beast(iv: int) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.genome = Genome.random(RandomNumberGenerator.new())
	for stat in Stat.all():
		Genes.set_value(beast.genome, GeneGroups.stat_group(stat), iv)
	return beast


func _line(genomes: Array) -> Array[Genome]:
	var line: Array[Genome] = []
	line.assign(genomes)
	return line


func test_averages_per_generation() -> void:
	_stats.record(_line([_beast(8).genome, _beast(20).genome]))
	_stats.record(_line([_beast(12).genome, _beast(24).genome]))
	assert_eq(_stats.get_generations(), 2)
	assert_almost_eq(_stats.get_iv(0), 10.0, 0.001)
	assert_almost_eq(_stats.get_iv(1), 22.0, 0.001)


func test_counts_defective_genes_and_ailments() -> void:
	var beast := _beast(16)
	Genes.make_defective(beast, Stat.Type.HP, 2)
	Genes.make_defective(beast, Stat.Type.SPEED, 1)
	_stats.record(_line([beast.genome]))
	assert_almost_eq(_stats.get_defective_genes(0), 3.0, 0.001)
	assert_almost_eq(_stats.get_ailments(0), 2.0, 0.001)
	assert_almost_eq(_stats.get_broken_share(0), 6.0 / 72.0, 0.001, "9 stats x 4 genes x 2")


func test_an_average_beast_has_full_strength() -> void:
	_stats.record(_line([_beast(_config.iv_placeholder).genome]))
	assert_almost_eq(_stats.get_strength(0), 1.0, 0.001)


func test_strength_rises_with_ivs_and_falls_with_ailments() -> void:
	_stats.record(_line([_beast(28).genome]))
	assert_gt(_stats.get_strength(0), 1.0)
	var weak := BreedingLineStats.new(_config, LEVEL)
	var beast := _beast(15)
	for stat in Stat.all():
		Genes.make_defective(beast, stat, 1)
	weak.record(_line([beast.genome]))
	assert_between(weak.get_strength(0), 0.85, 0.9, "every stat -10 % and a lower IV")


func test_report_has_one_row_per_wanted_generation() -> void:
	_stats.record(_line([_beast(8).genome, _beast(12).genome, _beast(20).genome]))
	var rows := _stats.report([0, 2, 9]).split("\n")
	assert_eq(rows.size(), 3, "header and two rows; generation 9 was not bred")
	assert_string_contains(rows[2], "20.0")
```

- [ ] **Step 2: Implement**

`core/balance/breeding_line_stats.gd`:

```gdscript
class_name BreedingLineStats
extends RefCounted
## Averages per generation over many breeding lines (BreedingLine.run): IVs, defects, and what both
## mean for the finished stats.

var _config: StatConfig
var _level: int
var _lines := 0
# One total over all lines per generation.
var _iv_sums: Array[int] = []
var _defective: Array[int] = []
var _ailments: Array[int] = []
var _broken: Array[int] = []
var _strength: Array[float] = []


## [param level]: the level at which [method get_strength] compares the stats.
func _init(config: StatConfig, level: int) -> void:
	_config = config
	_level = level


## Adds one line; every line must have the same number of generations.
func record(line: Array[Genome]) -> void:
	if _lines == 0:
		for totals: Array in [_iv_sums, _defective, _ailments, _broken, _strength]:
			totals.resize(line.size())
			totals.fill(0)
	assert(line.size() == _iv_sums.size(), "Every line needs the same number of generations")
	_lines += 1
	for generation in line.size():
		var genome := line[generation]
		_iv_sums[generation] += BreedingLine.iv_sum(genome)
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
		"%4s %6s %10s %9s %9s %11s" % ["Gen", "IV", "Defective", "Ailments", "Broken %", "Strength %"]
	]
	for generation: int in generations:
		if generation < get_generations():
			var row := [
				generation,
				get_iv(generation),
				get_defective_genes(generation),
				get_ailments(generation),
				get_broken_share(generation) * 100.0,
				get_strength(generation) * 100.0,
			]
			lines.append("%4d %6.1f %10.2f %9.2f %9.1f %11.1f" % row)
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
```

`tools/breeding_sim.gd`:

```gdscript
extends SceneTree
## Headless simulation of breeding lines (Breeding spec §10 item 6): how IVs and defects develop
## over the generations, one table per way of breeding. No battles.
##
## Run via ./scripts/breeding.ps1. Arguments after "--":
## - --lines=<n> (default 300): independent lines per table
## - --generations=<n> (default 12)
## - --level=<1–256> (default 0 = StatConfig.default_level): level of the column Strength
## - --seed=<n> (default 1): the same seed gives the same tables

## Name, children per generation, fresh mate every n generations (see BreedingLine).
const WAYS := [
	["Siblings only, no selection", 2, 0],
	["Fresh mates only, no selection", 1, 1],
	["Siblings, a fresh mate every 3rd generation, no selection", 2, 3],
	["Siblings only, best of 8", 8, 0],
	["Fresh mates only, best of 8", 8, 1],
	["Siblings, a fresh mate every 3rd generation, best of 8", 8, 3],
]
const SHOWN_GENERATIONS := [0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 30]


func _init() -> void:
	var options := _parse_args()
	var config: StatConfig = load(BeastActor.STAT_CONFIG_PATH)
	var genetics: GeneticsConfig = load(GeneticsConfig.PATH)
	var level: int = options.level if options.level > 0 else config.default_level
	if options.lines < 1 or options.generations < 1 or level > StatFormula.MAX_LEVEL:
		push_error("Bad options: %s" % options)
		quit(1)
		return
	print(
		(
			"Breeding lines: %d per table, mutation %.1f %%, wild %.1f %% broken, level %d, seed %d"
			% [
				options.lines,
				genetics.mutation_chance * 100.0,
				genetics.wild_broken_chance * 100.0,
				level,
				options.seed,
			]
		)
	)
	for way: Array in WAYS:
		var rng := RandomNumberGenerator.new()
		rng.seed = options.seed
		var line := BreedingLine.new(way[1], way[2])
		var stats := BreedingLineStats.new(config, level)
		for i in options.lines:
			stats.record(line.run(options.generations, genetics, rng))
		print("\n%s\n%s" % [way[0], stats.report(SHOWN_GENERATIONS)])
	quit()


func _parse_args() -> Dictionary:
	var options := {"lines": 300, "generations": 12, "level": 0, "seed": 1}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=")
		if parts.size() == 2 and options.has(parts[0]):
			options[parts[0]] = int(parts[1])
	return options
```

`scripts/breeding.ps1` (CRLF):

```powershell
# Headless simulation of breeding lines (tools/breeding_sim.gd): IVs, defects and stat strength per
# generation for siblings, fresh mates and selection by IV (Breeding spec §10 item 6).
# Usage: ./scripts/breeding.ps1 [-Lines 300] [-Generations 12] [-Level 0] [-Seed 1]
# -Level 0 = StatConfig.default_level.
param(
    [int]$Lines = 300,
    [int]$Generations = 12,
    [int]$Level = 0,
    [int]$Seed = 1
)
. (Join-Path $PSScriptRoot "tools.ps1")

$godot = Get-GodotBin
Push-Location $ProjectRoot
try {
    & $godot --headless --path . --import 2>&1 | Out-Null
    & $godot --headless --path . -s res://tools/breeding_sim.gd -- `
        "--lines=$Lines" "--generations=$Generations" "--level=$Level" "--seed=$Seed"
    exit $LASTEXITCODE
} finally {
    Pop-Location
}
```

- [ ] **Step 3:** Tests pass. `./scripts/breeding.ps1` prints six tables in about a minute or less, and the first
  two match the spec table of §4.4 (siblings 0.9 / 1.6 / 2.7 / 4.0, fresh mates 0.2).
- [ ] **Step 4: Commit** `feat: simulate breeding lines`

---

### Task 3: Bred and wild beasts in balance runs

- [ ] **Step 1: Failing tests**

`tests/unit/balance/test_defect_lead.gd`:

```gdscript
extends GutTest
## Tests for DefectLead (the healthier team) and for the counting in TeamLead.

const Fx = preload("res://tests/helpers/fixtures.gd")
const Genes = preload("res://tests/helpers/genes.gd")


## A team of one beast with [param defects] defective Strength genes.
func _team(defects: int) -> TeamSetup:
	var beast := BeastInstance.new()
	beast.species = Fx.species()
	beast.genome = Genome.random(RandomNumberGenerator.new())
	Genes.make_defective(beast, Stat.Type.STRENGTH, defects)
	var team := TeamSetup.new()
	team.members.append(TeamMember.of_beast(beast))
	return team


func _setup(team_a: TeamSetup, team_b: TeamSetup) -> BattleSetup:
	var setup := BattleSetup.new()
	setup.teams.assign([team_a, team_b])
	return setup


func test_the_team_with_fewer_defective_genes_leads() -> void:
	assert_eq(DefectLead.leader(_setup(_team(0), _team(2))), 0)
	assert_eq(DefectLead.leader(_setup(_team(3), _team(2))), 1)


func test_no_leader_when_equal_or_without_beasts() -> void:
	assert_eq(DefectLead.leader(_setup(_team(2), _team(2))), -1)
	var plain := TeamSetup.new()
	plain.members.append(TeamMember.of(Fx.species()))
	plain.members.append(null)
	assert_eq(DefectLead.leader(_setup(plain, _team(0))), -1)


func test_battles_without_a_leader_do_not_count() -> void:
	var lead := TeamLead.new("Lead", "the team ahead")
	lead.record(-1, 0)
	assert_eq(lead.get_battles(), 0)
	assert_eq(lead.report_line(), "")


func test_report_line_names_the_lead() -> void:
	var lead := DefectLead.new()
	lead.record(0, 0)
	assert_eq(
		lead.report_line(),
		"Health lead: the team with fewer defective genes won 1 of 1 (100.0 %)"
	)
```

`tests/unit/balance/test_genome_source.gd`:

```gdscript
extends GutTest
## Tests for GenomeSource: where the beasts of a balance run get their genomes from.

const Fx = preload("res://tests/helpers/fixtures.gd")
const LEVEL := 40

var _genetics: GeneticsConfig
var _rng: RandomNumberGenerator


func before_each() -> void:
	_genetics = GeneticsConfig.new()
	_rng = RandomNumberGenerator.new()
	_rng.seed = 7


func _beasts(source: GenomeSource, count: int) -> Array[BeastInstance]:
	var beasts: Array[BeastInstance] = []
	for i in count:
		beasts.append(
			source.create(Fx.species(), LEVEL, _rng, StatConfig.new(), XpConfig.new(), _genetics)
		)
	return beasts


func _has_defects(beast: BeastInstance) -> bool:
	return beast.get_defects().any(func(count: int) -> bool: return count > 0)


func test_random_beasts_never_have_ailments_but_wild_ones_can() -> void:
	_genetics.wild_broken_chance = 0.5
	assert_false(_beasts(GenomeSource.new(GenomeSource.RANDOM), 10).any(_has_defects))
	assert_true(_beasts(GenomeSource.new(GenomeSource.WILD), 10).any(_has_defects))


func test_bred_beasts_come_from_the_line() -> void:
	var source := GenomeSource.new(GenomeSource.BRED, BreedingLine.new(8), 5)
	var bred := 0
	for beast in _beasts(source, 10):
		bred += BreedingLine.iv_sum(beast.genome)
	var random := 0
	for beast in _beasts(GenomeSource.new(GenomeSource.RANDOM), 10):
		random += BreedingLine.iv_sum(beast.genome)
	assert_gt(bred, random + 200, "more than 20 IV points per beast")


func test_bred_beasts_have_level_training_and_sex() -> void:
	var source := GenomeSource.new(GenomeSource.BRED, BreedingLine.new(2), 1)
	var beast := _beasts(source, 1)[0]
	assert_eq(beast.level, LEVEL)
	assert_true(beast.training.any(func(points: int) -> bool: return points > 0))
	assert_true(Sex.matches(beast.sex, beast.species))


func test_known_kinds() -> void:
	assert_true(GenomeSource.is_known("bred"))
	assert_false(GenomeSource.is_known("cloned"))
```

`tests/unit/balance/test_balance_stats.gd`: append

```gdscript
func test_report_names_the_health_and_genome_lead() -> void:
	var stats := BalanceStats.new()
	assert_false(stats.report().contains("Health lead"))
	assert_false(stats.report().contains("Genome lead"))
	stats.defect_lead.record(1, 1)
	stats.genome_lead.record(0, 1)
	assert_string_contains(stats.report(), "Health lead: the team with fewer defective genes won 1")
	assert_string_contains(stats.report(), "Genome lead: team 0 won 0 of 1 (0.0 %)")
```

- [ ] **Step 2: Implement**

`core/balance/team_lead.gd`:

```gdscript
class_name TeamLead
extends RefCounted
## How often the team with some advantage wins the battles of a balance run. A battle that times
## out counts as not won.

var _label: String
var _who: String
var _battles := 0
var _wins := 0


## [param label] and [param who] name the lead in the report, e.g. "IV lead" and "the team with
## more IVs".
func _init(label: String, who: String) -> void:
	_label = label
	_who = who


## One battle: [param leader_team] had the advantage (-1 = nobody, not counted), [param winner] won
## (BattleRules.ONGOING for a timeout).
func record(leader_team: int, winner: int) -> void:
	if leader_team < 0:
		return
	_battles += 1
	if winner == leader_team:
		_wins += 1


func get_battles() -> int:
	return _battles


## Share of the counted battles that the leading team won; 0 without such battles.
func get_win_rate() -> float:
	return float(_wins) / _battles if _battles > 0 else 0.0


## "IV lead: the team with more IVs won 3 of 5 (60.0 %)"; "" without counted battles.
func report_line() -> String:
	if _battles == 0:
		return ""
	return (
		"%s: %s won %d of %d (%.1f %%)" % [_label, _who, _wins, _battles, get_win_rate() * 100.0]
	)
```

`core/balance/iv_lead.gd`:

```gdscript
class_name IvLead
extends TeamLead
## The IV lead of a balance run with individual genomes (Individual beasts spec §9 item 8): the team
## whose beasts have the higher IV sum, and how often that team wins.


func _init() -> void:
	super("IV lead", "the team with more IVs")


## The sum of all nine IVs of every member of [param team] that holds a beast; members without
## a beast (placeholders) and empty slots add 0.
static func team_iv_sum(team: TeamSetup) -> int:
	var total := 0
	for member in team.members:
		if member != null and member.beast != null:
			total += BreedingLine.iv_sum(member.beast.genome)
	return total


## The index of the team with the higher IV sum in [param setup] (two teams); -1 on a tie, which
## includes setups without beasts.
static func leader(setup: BattleSetup) -> int:
	assert(setup.teams.size() == 2, "The IV lead compares two teams")
	var first := team_iv_sum(setup.teams[0])
	var second := team_iv_sum(setup.teams[1])
	if first == second:
		return -1
	return 0 if first > second else 1
```

`core/balance/defect_lead.gd`:

```gdscript
class_name DefectLead
extends TeamLead
## The health lead of a balance run with individual genomes (Breeding spec §5): the team with fewer
## defective stat genes, and how often that team wins.


func _init() -> void:
	super("Health lead", "the team with fewer defective genes")


## The defective stat genes of all beasts of [param team]; placeholders and empty slots add 0.
static func team_defects(team: TeamSetup) -> int:
	var total := 0
	for member in team.members:
		if member != null and member.beast != null:
			for count in member.beast.get_defects():
				total += count
	return total


## The index of the healthier team in [param setup] (two teams); -1 when both are equal.
static func leader(setup: BattleSetup) -> int:
	assert(setup.teams.size() == 2, "The health lead compares two teams")
	var first := team_defects(setup.teams[0])
	var second := team_defects(setup.teams[1])
	if first == second:
		return -1
	return 0 if first < second else 1
```

`core/balance/genome_source.gd`:

```gdscript
class_name GenomeSource
extends RefCounted
## Where the beasts of one team in a balance run get their genomes from (Breeding spec §10 item 6).

## No genomes: placeholder IVs, no training, no ailments.
const PLACEHOLDER := "placeholder"
## Like starters and enemies: random, never an ailment.
const RANDOM := "random"
## Like caught beasts: random, ailments possible.
const WILD := "wild"
## The last generation of a BreedingLine.
const BRED := "bred"
const KINDS: Array[String] = [PLACEHOLDER, RANDOM, WILD, BRED]

var kind: String
## Only used by BRED: every beast comes from a line of its own.
var line: BreedingLine
var generations: int


func _init(
	source_kind: String, breeding_line: BreedingLine = null, line_generations: int = 0
) -> void:
	assert(is_known(source_kind), "Unknown genome source %s" % source_kind)
	assert(source_kind != BRED or breeding_line != null, "Bred genomes need a breeding line")
	kind = source_kind
	line = breeding_line
	generations = line_generations


static func is_known(source_kind: String) -> bool:
	return KINDS.has(source_kind)


## A new beast at [param level] with the automatic training of its level. Not for PLACEHOLDER.
func create(
	species: BeastSpeciesData,
	level: int,
	rng: RandomNumberGenerator,
	config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig,
) -> BeastInstance:
	assert(kind != PLACEHOLDER, "Placeholders are not individual beasts")
	if kind != BRED:
		return BeastInstance.create(
			species, level, rng, config, xp_config, genetics, kind == WILD
		)
	var genome: Genome = line.run(generations, genetics, rng).back()
	var beast := BeastInstance.of_genome(species, level, genome, config, xp_config)
	beast.sex = Sex.random(species, rng)
	return beast
```

`core/balance/balance_stats.gd`: the new leads and their report lines

```gdscript
## The IV lead of runs with individual genomes.
var iv_lead := IvLead.new()
## The health lead of runs with individual genomes.
var defect_lead := DefectLead.new()
## Runs whose teams get their genomes from different sources: how often team 0 wins.
var genome_lead := TeamLead.new("Genome lead", "team 0")
```

```gdscript
	for lead: TeamLead in [iv_lead, defect_lead, genome_lead]:
		var lead_line := lead.report_line()
		if not lead_line.is_empty():
			lines.append(lead_line)
```

`tools/balance_sim.gd`: `--genomes=<team 0>[,<team 1>]`, `--generations`, `--litter`, `--fresh-every`.
`--random-genomes=true` equals `--genomes=random`. Placeholders cannot be mixed with other sources, because the
battle scene gives every member of an individual setup a genome. `_with_random_genomes` becomes:

```gdscript
## [param setup] with individual beasts: every member becomes a throw-away beast with a genome from
## the source of its team (GenomeSource) and the automatic training of its level. The battle scene
## keeps these beasts, so the leads are measured on the genomes that fight.
func _give_beasts(
	setup: BattleSetup,
	sources: Array[GenomeSource],
	config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig
) -> void:
	setup.individual_beasts = true
	for index in setup.teams.size():
		var team := setup.teams[index]
		for slot in team.members.size():
			var member := team.members[slot]
			var beast := sources[index].create(
				member.species, member.level, _rng, config, xp_config, genetics
			)
			if not member.loadout.is_empty():
				beast.loadout.assign(member.loadout)
			team.members[slot] = TeamMember.of_beast(beast)
```

`_play` records the leads:

```gdscript
	_stats.iv_lead.record(IvLead.leader(setup), winner)
	_stats.defect_lead.record(DefectLead.leader(setup), winner)
	if _mixed_genomes:
		_stats.genome_lead.record(0, winner)
```

`scripts/balance.ps1`: new parameters `-Genomes`, `-Generations 8`, `-Litter 2`, `-FreshEvery 0`, handed on as they
are; `-RandomGenomes` stays.

- [ ] **Step 3:** Tests pass. Short runs work: `-Genomes wild`, `-Genomes bred,random`, `-RandomGenomes`,
  and without genomes. Wrong names and mixed placeholders end with an error and exit code 1.
- [ ] **Step 4: Commit** `feat: wild and bred genomes in balance runs`

---

### Task 4: Measure and log

- [ ] **Step 1: Breeding lines** `./scripts/breeding.ps1` with 1,000 lines and 12 generations.
- [ ] **Step 2: Battles**, default loadouts, trainer `normal`, `StatConfig.default_level` unless noted. Independent
  runs go in parallel processes, a few at a time, and their counts are added up.

| # | Run | Question | Runs |
|---|---|---|---|
| 1 | wild vs wild | Does the wild population shift the species? | 3 |
| 2 | siblings (8 generations, no selection) vs random | What does careless inbreeding cost? | 3 |
| 3 | siblings, best of 8 by two stats vs random | What is a selected but inbred line worth? | 3 |
| 4 | 10 generations, best of 8 by two stats, fresh mate every 3rd vs random | What is a well-kept line worth? | 3 |
| 5 | perfect vs random | What could breeding reach at most? | 3 |
| 6 | runs 2 and 5 at level 5 | The same when IVs hardly count | 3 each |
| 7 | random vs random (added after the review) | Does team 0 win half without an advantage? | 3 |
| 8 | 12 generations, fresh mate every 3rd, with and without selection, vs random (added after the review) | The same line just before fresh blood | 3 each |

- [ ] **Step 3:** New section "2026-12-22 — Breeding" in `docs/balance.md`: how to run, tables, assessment, levers (not
  applied), open points. Add the new options to the head of the file and the new script to `CLAUDE.md`.
- [ ] **Step 4: Commit** `docs: breeding lines and ailments in the balance log`

---

### Task 5: Final checks

- [ ] **Step 1:** Lint clean; full suite passes and grew by the new tests.
- [ ] **Step 2:** A fresh subagent reviews the branch: code against spec, and the numbers in the log against the raw
  output. Fix what is confirmed.
- [ ] **Step 3:** Summarize with the results and possible levers, and wait for approval before merging and ticking
  "Breeding balancing" in `ROADMAP.md`.
