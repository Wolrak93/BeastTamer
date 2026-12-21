# Progression Balancing Implementation Plan (Cycle 3.2, item 8)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Balance runs can give every beast a random genome. They report how often the team with the
higher IVs wins. A run matrix at level 5 and level 128, with level gaps, is measured and logged in
`docs/balance.md`. Nothing is tuned.

**Architecture:**
- A new pure-logic class `IvLead` (`core/balance/`) computes the IV sum of a team and the team that
  leads. It also counts how often that team wins. `BalanceStats` holds one `IvLead` as a public
  member, like `abilities`, and adds its line to the report.
- `tools/balance_sim.gd` gets `--random-genomes=true`, which sets `individual_beasts` and resolves the
  setup before the battle. `scripts/balance.ps1` gets the switch `-RandomGenomes`.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit, PowerShell scripts.

**Spec:** `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` §7.1 (`-RandomGenomes`),
§9 item 8 (run matrix, measure and log only), §10.

---

## Conventions for every task

- Branch: `feature/progression-balancing`, created from `development` in Task 0.
- Tests run from the project root in PowerShell. The Bash tool can call
  `powershell -NoProfile -ExecutionPolicy Bypass -File ./scripts/test.ps1 ...`.
  - One script: `./scripts/test.ps1 -gselect=<script name>`.
  - All: `./scripts/test.ps1` takes about 3 minutes, so use a long timeout. It creates `.gd.uid`
    files for new scripts; commit them.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits:
  - line length 100;
  - at most 20 public methods per file (tests, `before_each` and `after_each` count);
  - at most 6 returns per function;
  - member order: signals, enums, consts, static vars, exports, public vars, private vars, onready
    vars, functions.
- TDD: run every new test and watch it fail before you write the production code. Report the failure
  you saw.
- LF line endings, tabs, valid UTF-8.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no
  merge.
- Never stage `assets/models/quaternius_ultimate_monsters/Tribal_Atlas_Monsters.png.import` (an
  unrelated editor re-import).

## Design decisions (made while planning)

- **Where the IV lead lives:** `BalanceStats` already has 17 public methods, so three more would hit
  the limit of 20. The IV lead therefore gets its own class `IvLead`. `BalanceStats.iv_lead` is a
  public member, as `abilities` is.
- **IV sum of a team:** the nine IVs of every member that holds a beast. Members without a beast add 0.
  `IvLead.leader(setup)` returns the team index with the higher sum. It returns −1 when the sums are
  equal or no member holds a beast, so placeholder runs never count an IV lead. It expects two teams,
  as every balance run has.
- **A battle that times out** counts as a loss for the leader, the same rule as the level lead.
- **Flag syntax:** the sim's parser only reads `name=value`, so `balance.ps1` always passes
  `--random-genomes=true` or `--random-genomes=false`. `-RandomGenomes` is a PowerShell switch.
- **Resolving in the sim:** with `--random-genomes=true` the sim sets `setup.individual_beasts = true`
  and calls `setup.resolved([], _rng, config, xp_config)` before the battle. The members are fixed
  species, never random ones, so no roster is needed. The battle scene resolves the setup again, which
  keeps the instances: `_give_instances` skips members that already hold a beast. The genome the IV
  lead is computed from is therefore the one that fights.
- **Header line:** the sim's first line also says `placeholders` or `random genomes`, so every saved
  output names its mode.

## File map

| File | Change |
|---|---|
| `core/balance/iv_lead.gd` | **new**: `IvLead` |
| `core/balance/balance_stats.gd` | `iv_lead` member, report line |
| `tools/balance_sim.gd` | `--random-genomes`, resolve before the battle, record the IV lead |
| `scripts/balance.ps1` | `-RandomGenomes` switch |
| `docs/balance.md` | how-to section, new log section (Task 4) |
| Tests | new: `tests/unit/balance/test_iv_lead.gd`; changed: `tests/unit/balance/test_balance_stats.gd` |
| `ROADMAP.md` | Task 4 |

---

### Task 0: Branch and baseline

- [ ] **Step 1:** Run `git checkout development` and then `git checkout -b feature/progression-balancing`.
- [ ] **Step 2:** Run `./scripts/test.ps1`; all 1093 tests should pass. Run `./scripts/lint.ps1`; it
  should report no problems.

---

### Task 1: `IvLead` and its report line

**Files:**
- Create: `core/balance/iv_lead.gd`
- Modify: `core/balance/balance_stats.gd`
- Test: `tests/unit/balance/test_iv_lead.gd` (new), `tests/unit/balance/test_balance_stats.gd`

- [ ] **Step 1: Write the failing tests.** Create `tests/unit/balance/test_iv_lead.gd`:

```gdscript
extends GutTest
## Tests for IvLead: the IV sum of a team and how often the team with more IVs wins (Individual
## beasts spec §9 item 8).

const Fx = preload("res://tests/helpers/fixtures.gd")


## A beast whose nine IVs are all [param iv] (a multiple of 4: four alleles of iv / 4 each).
func _beast_with_iv(iv: int) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.species = Fx.species()
	for stat in Stat.all():
		var genes: Array[Gene] = []
		for i in GeneGroups.STAT_GENES:
			genes.append(Gene.new(Allele.new(iv / 4.0), Allele.new()))
		beast.genome.set_group(GeneGroups.stat_group(stat), genes)
	return beast


func _team(beasts: Array) -> TeamSetup:
	var team := TeamSetup.new()
	for beast: BeastInstance in beasts:
		team.members.append(TeamMember.of_beast(beast))
	return team


func _setup(team_a: TeamSetup, team_b: TeamSetup) -> BattleSetup:
	var setup := BattleSetup.new()
	setup.teams.assign([team_a, team_b])
	return setup


func test_team_iv_sum_adds_every_iv_of_every_beast() -> void:
	var team := _team([_beast_with_iv(8), _beast_with_iv(20)])
	assert_eq(IvLead.team_iv_sum(team), 9 * 8 + 9 * 20)


func test_members_without_a_beast_add_nothing() -> void:
	var team := _team([_beast_with_iv(8)])
	team.members.append(TeamMember.of(Fx.species()))
	team.members.append(null)
	assert_eq(IvLead.team_iv_sum(team), 9 * 8)


func test_leader_is_the_team_with_more_ivs() -> void:
	var low := _team([_beast_with_iv(8)])
	var high := _team([_beast_with_iv(20)])
	assert_eq(IvLead.leader(_setup(high, low)), 0)
	assert_eq(IvLead.leader(_setup(low, high)), 1)


func test_no_leader_on_a_tie_or_without_beasts() -> void:
	assert_eq(IvLead.leader(_setup(_team([_beast_with_iv(8)]), _team([_beast_with_iv(8)]))), -1)
	var plain := TeamSetup.new()
	plain.members.append(TeamMember.of(Fx.species()))
	var other := TeamSetup.new()
	other.members.append(TeamMember.of(Fx.species()))
	assert_eq(IvLead.leader(_setup(plain, other)), -1)


func test_win_rate_counts_timeouts_as_not_won() -> void:
	var lead := IvLead.new()
	lead.record(0, 0)
	lead.record(1, 0)
	lead.record(1, 1)
	lead.record(0, BattleRules.ONGOING)
	assert_eq(lead.get_battles(), 4)
	assert_almost_eq(lead.get_win_rate(), 0.5, 0.001)


func test_report_line() -> void:
	var lead := IvLead.new()
	assert_eq(lead.report_line(), "", "no line without IV-lead battles")
	lead.record(0, 0)
	lead.record(1, 0)
	assert_eq(lead.report_line(), "IV lead: the team with more IVs won 1 of 2 (50.0 %)")
```

Append to `tests/unit/balance/test_balance_stats.gd`:

```gdscript


func test_report_names_the_iv_lead() -> void:
	var stats := BalanceStats.new()
	stats.record_battle([[&"a"], [&"b"]], 0, 10.0)
	assert_false(stats.report().contains("IV lead"), "no line without IV-lead battles")
	stats.iv_lead.record(0, 0)
	assert_string_contains(stats.report(), "IV lead: the team with more IVs won 1 of 1 (100.0 %)")
```

> Check `tests/helpers/fixtures.gd` before relying on it. `Fx.species()` must return a
> `BeastSpeciesData` that `TeamMember.of` accepts, and `TeamSetup.members` must accept `null`
> entries (`TeamSelection` stores empty slots as null). If `members` is a typed array that refuses
> `null`, drop the `null` line from `test_members_without_a_beast_add_nothing` and say so in your
> report.

- [ ] **Step 2:** Run `-gselect=test_iv_lead` and `-gselect=test_balance_stats`. Both should FAIL,
  because `IvLead` and `BalanceStats.iv_lead` do not exist yet.

- [ ] **Step 3: Implement.** Create `core/balance/iv_lead.gd`:

```gdscript
class_name IvLead
extends RefCounted
## The IV lead of a balance run with random genomes (Individual beasts spec §9 item 8): the team
## whose beasts have the higher IV sum, and how often that team wins. Like the level lead in
## BalanceStats; a battle that times out counts as not won.

var _battles := 0
var _wins := 0


## The sum of all nine IVs of every member of [param team] that holds a beast; members without
## a beast (placeholders) and empty slots add 0.
static func team_iv_sum(team: TeamSetup) -> int:
	var total := 0
	for member in team.members:
		if member == null or member.beast == null:
			continue
		for iv in member.beast.get_ivs():
			total += iv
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


## One battle with an IV lead: [param leader] had more IVs, [param winner] won
## (BattleRules.ONGOING for a timeout).
func record(leader_team: int, winner: int) -> void:
	_battles += 1
	if winner == leader_team:
		_wins += 1


func get_battles() -> int:
	return _battles


## Share of the IV-lead battles that the team with more IVs won; 0 without such battles.
func get_win_rate() -> float:
	return float(_wins) / _battles if _battles > 0 else 0.0


## "IV lead: the team with more IVs won 3 of 5 (60.0 %)"; "" without IV-lead battles.
func report_line() -> String:
	if _battles == 0:
		return ""
	return (
		"IV lead: the team with more IVs won %d of %d (%.1f %%)"
		% [_wins, _battles, get_win_rate() * 100.0]
	)
```

In `core/balance/balance_stats.gd`:
- Extend the class doc comment's list with a line `## - battles with an IV lead (random genomes): see [member iv_lead]`.
- Add after `var abilities := AbilityStats.new()`:

```gdscript
## The IV lead of runs with random genomes.
var iv_lead := IvLead.new()
```

- In `report()`, right after the `if _lead_battles > 0:` block, add:

```gdscript
	var iv_line := iv_lead.report_line()
	if not iv_line.is_empty():
		lines.append(iv_line)
```

- [ ] **Step 4:** Run `-gselect=test_iv_lead`, `-gselect=test_balance_stats` and
  `-gselect=test_ability_stats`; all should PASS. Run the lint; it should be clean.

- [ ] **Step 5: Commit.**

```bash
git add core/balance/iv_lead.gd core/balance/iv_lead.gd.uid core/balance/balance_stats.gd tests/unit/balance/test_iv_lead.gd tests/unit/balance/test_iv_lead.gd.uid tests/unit/balance/test_balance_stats.gd
git commit -m "feat: IV lead for balance runs"
```

---

### Task 2: `-RandomGenomes` in the balance sim

**Files:**
- Modify: `tools/balance_sim.gd`, `scripts/balance.ps1`, `docs/balance.md` (the how-to at the top)

The sim is a `SceneTree` script. It has no unit tests and is checked by running it.

- [ ] **Step 1: The sim.** In `tools/balance_sim.gd`:
  - Doc comment: after the `--level-gap` entry, add:

```gdscript
## - --random-genomes=true|false (default false): every beast gets a random genome and the
##   automatic training of its level (BattleSetup.individual_beasts), and the report gives the
##   win rate of the team with the higher IV sum (IvLead)
```

  - In `_parse_args`, add `"random_genomes": false,` to the defaults (after `"level_gap": 0,`) and a
    match arm:

```gdscript
			"random-genomes":
				options.random_genomes = parts[1].to_lower() == "true"
```

  - In `_init`, after `var config: StatConfig = load(BeastActor.STAT_CONFIG_PATH)`, add
    `var xp_config: XpConfig = load(XpConfig.PATH)`.
  - Header print: change the format to
    `"Balance run: %d beasts, %d match-ups x %d run(s), trainer %s, %s loadouts, levels %s, %s"`
    and append `"random genomes" if options.random_genomes else "placeholders"` to the array.
  - The match-up loop becomes:

```gdscript
	for run in options.runs:
		for matchup: Array in matchups:
			var setup := _setup_for(matchup, roster, trainer, random, levels)
			if options.random_genomes:
				setup = _with_random_genomes(setup, config, xp_config)
			await _play(matchup, setup, options.timeout, leader)
```

  - Add after `_setup_for`:

```gdscript
## [param setup] with individual beasts: every member becomes a throw-away instance with a random
## genome and the automatic training of its level (BattleSetup.resolved). The battle scene keeps
## these instances when it resolves the setup again, so the IV lead is measured on the genomes
## that fight.
func _with_random_genomes(
	setup: BattleSetup, config: StatConfig, xp_config: XpConfig
) -> BattleSetup:
	setup.individual_beasts = true
	return setup.resolved([], _rng, config, xp_config)
```

  - In `_play`, after `_stats.abilities.record_loadouts(...)`, add:

```gdscript
	var iv_leader := IvLead.leader(setup)
	if iv_leader >= 0:
		_stats.iv_lead.record(iv_leader, winner)
```

- [ ] **Step 2: The script.** In `scripts/balance.ps1`:
  - Usage comment: add `[-RandomGenomes]` to the second usage line, and add the line
    `# -RandomGenomes gives every beast a random genome and the automatic training of its level.`
  - In `param(...)`, add `[switch]$RandomGenomes` after `[int]$LevelGap = 0` (with a comma after
    the `LevelGap` line).
  - Extend the argument list of the sim call. The last line becomes
    `"--level=$Level" "--level-gap=$LevelGap" "--random-genomes=$($RandomGenomes.IsPresent)"`.
    `IsPresent` prints `True` or `False`, and the sim compares in lower case.

- [ ] **Step 3: The how-to.** In `docs/balance.md`, after the paragraph that explains `-Level` and
  `-LevelGap`, add:

```markdown
`-RandomGenomes` gives every beast a random genome and the automatic training of its level (Individual
beasts spec §7.1). Without it every beast uses the placeholders (IV 15, no training). With it, the
report line `IV lead` gives the win rate of the team with the higher IV sum (all nine IVs of both
beasts; battles with equal sums are not counted).
```

- [ ] **Step 4: Smoke run.** The sim needs no unit test, but it must run. Use a short timeout so the
  smoke check stays quick. Run
  `powershell -NoProfile -ExecutionPolicy Bypass -File ./scripts/balance.ps1 -Level 5 -RandomGenomes`
  with a long tool timeout (about 3 minutes). Check:
  - the header ends with `random genomes` and shows `levels [5, 5]`;
  - the report has an `IV lead:` line with roughly 80–90 battles (all 90 minus ties);
  - the exit code is 0 and there are no script errors.

  Then run `./scripts/balance.ps1 -Level 5` (without the switch). The header should end with
  `placeholders`, and the report should have no `IV lead` line. Report both summary lines.

- [ ] **Step 5:** Run `./scripts/lint.ps1`, which also lints `tools/`; it should be clean. Run the whole
  suite; it should pass.

- [ ] **Step 6: Commit.**

```bash
git add tools/balance_sim.gd scripts/balance.ps1 docs/balance.md
git commit -m "feat: balance runs with random genomes"
```

---

### Task 3: The run matrix

No code changes. Run each line from the project root and save its full output to a file in the
session scratchpad (an absolute path outside the repo). Use a long tool timeout or run in the
background: 90 match-ups take about 1.5 minutes per run, so the matrix takes about 25 minutes. Do not
commit the outputs.

| # | Command | Output file |
|---|---|---|
| 1 | `./scripts/balance.ps1 -Level 5 -Runs 3` | `run1_l5_placeholders.txt` |
| 2 | `./scripts/balance.ps1 -Level 5 -Runs 3 -RandomGenomes` | `run2_l5_genomes.txt` |
| 3 | `./scripts/balance.ps1 -Level 5 -LevelGap 3 -Runs 2 -RandomGenomes` | `run3_l8v5_genomes.txt` |
| 4 | `./scripts/balance.ps1 -Level 5 -LevelGap 10 -Runs 2 -RandomGenomes` | `run4_l15v5_genomes.txt` |
| 5 | `./scripts/balance.ps1 -Runs 3 -RandomGenomes` | `run5_l128_genomes.txt` |
| 6 | `./scripts/balance.ps1 -LevelGap 12 -Runs 2 -RandomGenomes` | `run6_l140v128_genomes.txt` |

- [ ] **Step 1:** Run runs 1–6 one after another, never in parallel: they share the Godot import
  cache, and parallel runs would distort each other's timing.
- [ ] **Step 2:** From each output, collect:
  - the summary line (battles, timeouts, average/min/max duration);
  - the `Level lead` and `IV lead` lines;
  - the beast table (win %, damage and damage taken per battle);
  - every `Timeout:` line.
- [ ] **Step 3:** Also compute a stat sample for the log, using a throw-away `-s` script or the
  editor's script runner. It shows how coarse level 5 is. For each species, print the nine stats at
  level 5 and at level 128 for IV 0 / training 0 and for IV 31 / training 0, using
  `StatBlock.compute(species, level, config, ivs, training)`.
  - Put the script in the scratchpad, not the repo. If running it is awkward, compute the values from
    the formula in `core/stats/stat_formula.gd` and say so.

---

### Task 4: The log and the docs

**Files:** `docs/balance.md`, `ROADMAP.md`.

- [ ] **Step 1: Log section.** Append to `docs/balance.md` a section
  `## 2026-12-21 — Progression (feature/progression-balancing)` with:
  1. One paragraph: the plan, the decision "measure and log only, no tuning" (user, 2026-12-21) and the
     run matrix (copy the table from Task 3 as `# / Run / Runs`).
  2. **Stats at level 5:** a short table from Task 3 Step 3. List per species the range of each stat
     between IV 0 and IV 31 at level 5 and at level 128. Add one sentence on what that means: how many
     stat points the IVs are worth at each level.
  3. **Win rates:** one table, with the beasts as rows and the runs as columns. Add the level 128
     placeholder column from the last final check (the "Default 128 (3)" column of
     `## 2026-12-20 — Combat model v2` → `### Final check`) for comparison.
  4. **Battles:** one table per run with average duration (min, max) and timeouts. Add one line for the
     level 5 average against the level 128 average, in percent. The aim is within ±20 %.
  5. **Leads:** the level lead of runs 3, 4 and 6 and the IV lead of runs 2–6, each as "won X of Y
     (Z %)".
  6. **Assessment** (bullets, written from the numbers):
     - Does level 5 keep every beast within 40–60 % (spec §10 target: no species clearly dominant or
       hopeless at level 5)?
     - How much do genes decide? Use the IV lead at level 5 against level 128.
     - What do one win (+3 levels) and three wins (+10 levels) of lead mean at level 5, against +12 at
       level 128? This is the early snowball question for 3–4 level-ups per win.
  7. **Levers, not applied** (bullets): for each problem the numbers show, name the config value that
     would address it, without changing it. Examples:
     - `XpConfig.curve_scale` and `curve_exponent`: level-ups per win early on;
     - `XpConfig.ratio_exponent`, `ratio_min` and `ratio_max`: XP against stronger or weaker enemies;
     - `StatConfig.damage_scale` or `default_level`;
     - the `+5` / `+10` flat bonuses in `StatFormula`, which dominate at low levels.
     Only name what the numbers support.
  8. **Open points for the playtest:** carry over what is still open and add what this pass found.
  Match the style of the earlier sections: short sentences, numbers with one decimal, no marketing
  words.
- [ ] **Step 2:** In `ROADMAP.md`, tick `Progression balancing`.
- [ ] **Step 3: Commit.**

```bash
git add docs/balance.md ROADMAP.md
git commit -m "docs: progression balance runs"
```

- [ ] **Step 4:** Stop. Summarise the findings for the user and wait for "merge" (global CLAUDE.md:
  never merge without approval).
- [ ] **Step 5 (after "merge"):** This item completes Cycle 3.2.
  - Merge into `development` and push `development`.
  - Ask the user whether `development` should go into `master` now with a tag (global CLAUDE.md: end
    of a cycle). Cycle 3 as a whole still has sub-projects 3.3 and 3.4.
