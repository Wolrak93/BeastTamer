# BeastTamer — Individual Beasts Design (Cycle 3, sub-project 2)

Date: 2026-12-20 · Status: approved by user in brainstorming, written spec awaiting review ·
Builds on: `2026-12-19-combat-model-v2-design.md` (Cycle 3.1)

## 1. Goal

Beasts stop being species copies and become individuals: each beast in the player's collection has its
own genome (from which its IVs come), its own level and XP, its own training and its own loadout. The
collection is saved in one of three save slots.

The Cycle 3.1 stat formula stays unchanged. Its IV and training placeholders (`StatConfig.iv_placeholder`,
`training_placeholder`) get real values per beast.

Out of scope for this sub-project:
- breeding, inheritance, broken genes in play, size / colour / shininess genes (sub-project 3). The genome
  model is built so that they fit in later (§3).
- catching beasts and wild encounters (sub-project 4). Until then, beasts come from a starter collection
  and a debug-only generator (§7).
- a gene analysis that reveals alleles to the player (possible later, Cycle 4)

## 2. Decisions

| Topic | Decision |
|---|---|
| Source of beasts | Starter collection (one beast per species) plus a generator for development |
| Enemy beasts | Throw-away instances per battle: chosen species and level, random genome, automatic training for their level |
| Gene | A pair of alleles: one active (expressed) and one recessive (only inherited) |
| Allele | A float, 0 ≤ value < 8, and a `broken` flag |
| IV | Four genes per stat; IV = floor(sum of the four active alleles), so 0–31 |
| Random alleles | Uniform over [0, 8); the sum of four gives a bell curve; the floored IV averages about 15.5 |
| Inheritance (sub-project 3) | The child gets one random allele per gene from each parent; which of the two is active is random, except that a broken allele is always the recessive one |
| Extensibility | The genome holds gene groups; size, colour etc. are added as new groups |
| Training | One training focus (a stat) per beast; each level-up up to level 200 gives 1 point to the focus stat |
| Training limits | 0–63 per stat; 199 points in total (3 full stats plus 10) |
| XP pace | About 400 won battles from level 1 to 256 at equal level; 3–4 level-ups per win at level 5 |
| Starter level | 5 |
| Saving | Versioned JSON, 3 save slots, autosave |
| Visibility | The player sees only the IVs (the sums); all alleles are hidden, outside debug builds |
| Collection management | Own collection screen; team select only picks beasts and edits loadouts |
| Duplicates | Two beasts of the same species may be in the own team; the same beast never twice |
| Loadout | Belongs to the beast and is saved with it |

## 3. Genome

### 3.1 Units (`core/genetics/`, pure logic)

| Unit | Content |
|---|---|
| `Allele` | `value: float` (0 ≤ value < `MAX_VALUE` = 8.0), `broken: bool` |
| `Gene` | `active: Allele`, `recessive: Allele` |
| `Genome` | Gene groups: a `Dictionary` from group id (`StringName`) to `Array[Gene]` |
| `GeneGroups` | The group ids and their gene counts; in this sub-project the nine stat groups |

The nine stat groups are `stat_hp`, `stat_strength`, `stat_toughness`, `stat_precision`,
`stat_agility`, `stat_willpower`, `stat_resolve`, `stat_speed` and `stat_reflex`, with 4 genes each
(`GeneGroups.STAT_GENES = 4`). `GeneGroups.stat_group(stat)` maps a `Stat.Type` to its group id.

### 3.2 IVs

```
IV(stat) = floor(sum of the active allele values of the stat's 4 genes)    → 0–31
```

`Genome.get_iv(stat)` computes it, and `Genome.get_ivs()` returns all nine in `Stat.Type` order.
Broken alleles are never active (§2), so this sub-project needs no rule for them in the IV.

### 3.3 Random genomes

`Genome.random(rng)` fills every gene of every group with two new alleles. Each value is
`rng.randf() * MAX_VALUE`, clamped to just below `MAX_VALUE`, because `randf()` can return 1.0. Random
alleles are never broken. The sum averages 16 and the floored IV about 15.5 (close to the old placeholder 15); about two thirds of the IVs fall between 11 and 20.

### 3.4 Left for sub-project 3

- inheritance and recombination (the rule is fixed in §2)
- what a broken allele does, and what happens when both alleles of a gene are broken
- size, colour tone and shininess groups
- value semantics: genes and alleles are shared by reference (a `Genome` hands out its `Gene` objects),
  so breeding must build the child from copies of the parents' alleles, never from the objects
  themselves, or a later change to the child (e.g. breaking an allele) would change the parent too

Stat group ids are persisted in save files. `GeneGroups` lists them explicitly, so renaming a
`Stat.Type` key never orphans saved genes.

The genome stores groups generically, so sub-project 3 adds groups and rules without changing the
storage format beyond a schema version bump (§6.3).

## 4. Training

### 4.1 Values

Each beast has:
- `training: Array[int]`: nine values in `Stat.Type` order, each 0 to `StatConfig.training_max` (63)
- `focus: Stat.Type`: the stat that receives new training points
- `banked_points: int`: points that could not go into the focus because it was full

New `StatConfig` fields: `training_max = 63`, `training_last_level = 200`.

### 4.2 Rules

- Each level-up to a level ≤ `training_last_level` gives 1 training point. It goes into the focus stat,
  or into `banked_points` when the focus stat is at `training_max`.
- Changing the focus to a stat below `training_max` moves banked points into it, up to
  `training_max`. The rest stays banked.
- Invariant: `sum(training) + banked_points == min(level, training_last_level) − 1`. At level 200 and
  above that is 199 points: three full stats (189) and 10 more.

### 4.3 Automatic distribution

Used for enemies, starters and generated beasts: the budget for the level
(`min(level, training_last_level) − 1`) fills the species' three highest base values one after another,
each up to `training_max`. The rest goes into the fourth highest. Ties are broken by `Stat.Type` order.
The focus is then the first of these four stats that is not full (the fourth when all are full).
With the default config nothing is banked; only a `training_max` below 50 leaves points that fit
nowhere, and those are banked.

Example: a starter at level 5 has 4 points in its highest base stat, which is also its focus.

### 4.4 Stat block

`StatBlock.compute(species, level, config, ivs = [], training = [])`: empty arrays mean the
`StatConfig` placeholders, as before. The stat formula (Cycle 3.1 spec §3.2) is unchanged.

## 5. XP and levels

### 5.1 XP curve (`core/progression/`, values in `data/xp_config.tres`)

```
total_xp(L) = floor(curve_scale · L ^ curve_exponent) − floor(curve_scale)      (0 at level 1)
```

`XpConfig` start values: `curve_scale = 3`, `curve_exponent = 2.7`. `XpConfig` also holds
`starter_level = 5` (§6.6). The first draft (scale 10, exponent 2.55, 72 XP per level) came from a
continuous approximation; a simulation of whole battles showed only 2.4 level-ups per win at level 5,
so the curve was made steeper in `feature/xp-progression` (approved by the user).

### 5.2 XP from a battle

Each defeated enemy beast gives every own beast that took part:

```
xp = xp_per_level · L_enemy · clamp((L_enemy / L_own) ^ ratio_exponent, ratio_min, ratio_max)
```

Start values: `xp_per_level = 50`, `ratio_exponent = 1.0`, `ratio_min = 0.25`, `ratio_max = 2.0`.

- A win multiplies the beast's total by `win_bonus` (1.5).
- On a loss or a draw only the enemies that were actually defeated count, without the bonus.
- Every own beast that took part gets its full XP, knocked out or not. Nothing is split.
- No XP in practice battles (training dummies), in AI-vs-AI battles, and never for enemy instances.

`XpRules.battle_xp(own_level, defeated_enemy_levels, won, config)` computes it.

### 5.3 Calibration

The start values aim at the pace chosen in brainstorming, for a won 2v2 battle at equal level:

| Level | Level-ups per win |
|---|---|
| 5 | ~3.5 |
| 50 | ~1.2 |
| 150 | ~0.55 |
| 250 | ~0.4 |

From level 1 to 256 this takes about 400 won battles (399 in the simulation). A calibration test
checks it (§10). A win against a much stronger enemy is rewarded strongly (a level 5 beast beating two
level 50 enemies jumps to level 23). There is no cap per battle.

### 5.4 Level-ups

- XP are credited only after the battle. Stats stay fixed during a battle.
- One battle can give several level-ups. Each gives its training point (§4.2).
- At level 256 the XP stop at `total_xp(256)`. There is no overflow.
- `Progression.award(beast, xp, stat_config, xp_config)` applies XP and returns a `LevelUpResult`: old
  and new level, XP gained, and the training points given per stat (for the result panel).

## 6. Beast, collection and saving

### 6.1 `BeastInstance` (`core/collection/`, RefCounted)

| Field | Content |
|---|---|
| `id: int` | Unique within a save slot, handed out in increasing order by `Collection` |
| `species: BeastSpeciesData` | Saved as the species id |
| `nickname: String` | Empty = show the species' display name |
| `genome: Genome` | |
| `level: int`, `xp: int` | `xp` is the total XP; `level` always matches it |
| `training`, `focus`, `banked_points` | §4 |
| `loadout: Array[AbilityData]` | Saved as ability ids; empty = the species' default loadout |

- `BeastInstance.create(species, level, rng, stat_config, xp_config)`: random genome, `xp` =
  `total_xp(level)`, automatic training (§4.3), default loadout. Used for starters, the generator and
  enemies. Enemy instances get no id (`id = 0`) and are never added to a collection.
- `get_ivs()`, `get_display_name()`, `get_loadout()`, `set_focus(stat, stat_config)` (applies banked
  points, §4.2), `level_up(stat_config)` (returns the stat that got the training point,
  `TRAINING_BANKED` or `NO_TRAINING`). The training rules themselves (budget, focus order, automatic
  distribution) live in `TrainingRules`.

### 6.2 `Collection` and `SaveData`

- `Collection`: the beasts of a slot and the next free id; `add(beast)` (hands out the id),
  `remove(id)`, `find(id)`, `get_beasts()`.
- `SaveData`: `schema_version`, `created_at` and `played_at` (Unix time), the `Collection`, the last
  own team (beast ids in slot order, 0 = empty slot) and the raw entries of beasts that could not be
  loaded (§6.4).

### 6.3 Saving

- `SaveSerializer` (`core/collection/`, pure): `SaveData` ↔ `Dictionary`. Species and abilities are
  resolved by id through lookups passed in, so `core/` stays free of file access. The current schema
  version is 1.
- `SaveStore` (`battle/session/`): three slots under `user://saves/slot_<n>.json` (n = 1–3). It writes
  to a temp file first and then renames it, so a crash while saving does not destroy a save. Slot
  states: empty, ok (with a short summary: beast count, highest level, `played_at`), corrupt.
- The save directory is a parameter, so tests write to a temp directory.
- `GenomeSerializer` and `BeastSerializer` handle the parts; the JSON layout is in
  `docs/superpowers/plans/2026-12-20-save-system.md`. Ability ids are resolved through the beast's
  species pool. `SaveSlots` (`battle/session/`) joins store, serializer and starter collection and
  reports slot states (`SlotInfo`) quietly; load warnings are reported when a save is loaded to play.
- `SaveStore` writes with full float precision. Godot's JSON parser may still read a value back off
  by one or two units in the last digit, which never matters for an IV. Before the rename it reads
  the temp file back: a failed or partial write is removed and returned as an error, so it never
  replaces a good save. A left-over temp file without its slot file becomes the save when it holds a
  JSON object (a rename may remove the target before moving) and is removed otherwise.

### 6.4 Error handling

| Case | Behaviour |
|---|---|
| File unreadable or not valid JSON, or a newer schema version | Slot shown as corrupt; it can only be deleted, never overwritten silently |
| Unknown species id | The beast is skipped with a warning; its raw entry is kept in `SaveData` and written back unchanged |
| Unknown ability id | The ability is dropped from the loadout, as are duplicates and entries beyond four; an empty loadout means the default loadout |
| Team beast id not in the collection, not an id, or already in the team | Its team slot stays empty |
| Values out of range (level, training, allele) | Clamped on load, with a warning. `Allele` clamps silently (and turns NaN into 0), so the serializer checks the raw value before it builds the allele, to log the warning |

The serializer is the one place that normalises loaded data: IVs come only from the genome, a stat
group with a gene count other than `GeneGroups.STAT_GENES` is logged as out-of-range data, and
training is turned into exactly nine clamped values. JSON gives untyped arrays of floats, so they
are converted with `Array[int].assign()` before they reach `Combatant` or `StatBlock`, whose
`Array[int]` parameters would otherwise fail at runtime. `StatBlock.compute` checks the array sizes
only with `assert`, which release builds strip.

`BeastInstance` keeps its fields public (the serializer and `Progression` write them) and guards its
rules only with `assert`, so the serializer also checks, with a warning each:
- `focus` outside the nine stats → the species' first `TrainingRules.focus_order` stat
- negative `banked_points` → 0
- `sum(training) + banked_points` different from `TrainingRules.budget(level)` → surplus points are
  removed from the banked points first, then from the highest training values; missing points are
  added to the banked points, which then flow into the focus while it has room (as `set_focus` does)
- an id ≤ 0 or one that is already taken (`Collection.add` returns 0) → the beast is skipped and its
  raw entry kept, like an unknown species
- a stored next id at or below an existing id → `Collection` raises it on its own; it is also raised
  above the ids of raw entries, so a new beast never takes the id of a beast that could not be loaded
- numbers are read through `BeastSerializer.to_int` (JSON numbers are floats; huge values are kept
  within ±9·10^18 instead of wrapping around); fractional or non-numeric values are reported; `xp` below `total_xp(level)` is
  raised to it, so the XP bar starts at the beginning of the level instead of the beast silently
  absorbing XP

### 6.5 Autosave

`GameSession.save()` is called after every battle that gave XP, after every change in the collection
screen (focus, name, release, generator) and after loadout or team changes in team select.

### 6.6 New game

> Replaced by the New game spec §3.3: a new game has one chosen starter. The collection described here remains for scenes started without a save.

A new slot gets one beast per roster species (training dummies excluded) at level
`XpConfig.starter_level` (5). The own team is filled with the first beasts in
roster order.

## 7. Battle integration

### 7.1 Line-ups

- `TeamMember` gets `beast: BeastInstance` (not exported). For own members it is the collection
  object itself, not a copy; species, level and loadout then come from the beast.
- `Combatant` gets `ivs` and `training` (nine values each; empty = placeholders), and `BattleManager`
  passes them to `StatBlock.compute`.
- `BattleSetup` gets `@export var individual_beasts := false`. When it is set, `resolved()` creates a
  throw-away instance (`BeastInstance.create`) for every member without a `beast` (training dummies
  excluded), after drawing random members, the same way it draws them today. `resolved()` therefore
  takes the `StatConfig` and `XpConfig` in addition to roster and rng. A restart replays the resolved
  setup and so fights the same enemies with the same genomes. `BeastInstance.create` asserts a level
  of 1–256 and refuses training dummies, so `resolved()` turns a member level of 0 into
  `StatConfig.default_level` first and skips dummies.
- `TeamSelection.to_battle_setup()` sets `individual_beasts`. The setups in `data/battles/` (AI vs AI,
  balance runs) leave it unset and keep the placeholders, and so do training dummies.
  `balance.ps1 -RandomGenomes` sets it, so every beast of a balance run gets a random genome and
  automatic training instead.

### 7.2 After the battle

- `BattleScene._on_battle_ended` collects the levels of the defeated enemies, calls `XpRules` and
  `Progression.award` for every own member that has a `beast`, saves, and passes the results to the
  HUD. `BattleRewards` (`core/progression/`) holds this logic: the own beasts (`team_beasts`), the
  levels the defeated enemies fought at (`defeated_levels`, from the battle states), and the award.
  Only beasts of the loaded save's collection count: the throw-away instances a resolved setup gives
  own members without a collection beast get no XP, and without a loaded save nothing is given. The
  save is written only when an enemy was defeated (otherwise nobody gained XP).
- `BattleResultPanel` additionally shows, per own beast: "+N XP", an XP bar and, if levelled up,
  "Level 7 → 9, +2 training (Strength)". The bar shows `xp − total_xp(level)` of
  `total_xp(level + 1) − total_xp(level)` (a small `XpRules` helper; full at level 256); the XP before
  the award are `beast.xp − result.xp_gained`. The bar is not animated yet: it shows the state after
  the award.
- Practice battles show the panel as today, without XP.
- A restart after the end fights with the beasts' new state (new level and stats); the enemies stay
  the same.

### 7.3 Session

`GameSession` (autoload) gets the active slot, the loaded `SaveData`, `save()` and the slot handling
(`load_slot`, `new_game`, `delete_slot`), which go through `SaveStore`. Battle and UI code never touch
files directly.

## 8. Screens

### 8.1 Flow

```
Save select (new main scene)
   └─► Team select ◄──► Collection
          └─► Battle ─► Result (XP) ─► back to team select
```

### 8.2 Save select (`ui/save_select/`)

- Three slot cards. Empty: "New game". Ok: beast count, highest level, last played, "Continue" and
  "Delete" (with confirmation). Corrupt: a note and "Delete" only (with confirmation).
- `run/main_scene` points here.

### 8.3 Team select (changes)

- The own side picks from the collection instead of the species roster. A tile shows name, species and
  level. Beasts already in the team are greyed out (`TeamSelection` compares the beast itself, not the
  species). The middle column shows the own beasts while an own slot is selected and the species
  roster (with Random and the training dummy) while an enemy slot is selected. Two beasts of one
  species may share the team; the validator then refuses only the same beast twice.
- The own level control is removed: every beast has its own level. The enemy keeps its level
  control. On a fresh selection it starts at the rounded average level of the own team; a selection
  restored after a battle keeps the enemy level the player chose.
- Loadout editing works as today, writes to the beast and triggers an autosave.
- The stat preview of the info box uses the beast's IVs and training (today it uses the
  placeholders), so it matches the battle. Enemies show placeholder stats at the enemy level: their
  genomes are rolled when the battle starts.
- New buttons: "Collection" (with the collection screen, item 7) and "Change save" ("Change save" came with item 4: it saves and closes
  the active slot, then opens the save select).
- With fewer beasts than team slots, slots stay empty and FIGHT stays disabled ("Fill every slot").

### 8.4 Collection (`ui/collection/`)

- Left: all beasts, sortable by level or species. Right: the selected beast's details:
  - name (editable), species, creature types, level and XP bar
  - the nine stats as a table: value, IV, training (0–63)
  - focus selection and banked points
  - "Release" with confirmation; disabled while the beast is in the own team
- Debug builds only (`OS.is_debug_build()`):
  - generator: pick species and level, then "Create"
  - allele view: per stat the four genes with active and recessive value

Details (decided in the brainstorming for item 7):

- **Navigation:** team select gets a "Collection" button (no keyboard focus, so Enter still means
  FIGHT). It commits the own team to the save, stores its current selection as
  `GameSession.battle_setup` and calls `GameSession.go_to_collection()`. The collection's
  "Back (Esc)" returns with `go_to_team_select()`, which restores the selection like after a battle:
  the enemy picks, the enemy level and the trainer survive the visit.
- **Sorting:** a toggle "Level" / "Species". Level: descending, then species display name, then id.
  Species: display name ascending, then level descending, then id. Tiles show name, species and level,
  and mark beasts in the own team.
- **Rename:** the text is trimmed and cut to 16 characters (`NicknameRules`); an empty name shows the
  species' display name; duplicate names are allowed. It is applied on Enter or when the field loses
  focus, then autosaved.
- **Focus:** a drop-down of the nine stats, full stats (at `training_max`) marked. A change calls
  `set_focus` (banked points flow in), autosaves and redraws the stat table.
- **Release:** `SaveData.release(beast_id)` refuses beasts in `SaveData.team` and unknown ids, else
  removes the beast. The button is disabled with the note "In your team" for team members; otherwise a
  confirmation dialog comes first, then the release and an autosave.
- **XP bar:** progress from the current level's total XP to the next level's; full at level 256.
- **Empty collection:** the list shows "No beasts" and the detail panel stays empty.
- **Generator:** all species except the training dummy, level 1–256. "Create" adds the beast, selects it
  and autosaves.
- **Allele view:** per stat four genes, active and recessive value with two decimals; broken alleles
  are marked.
- **Started without a session** (from the editor): an unsaved starter collection, as in team select.

## 9. Delivery (feature branches)

1. `feature/genome`: `Allele`, `Gene`, `Genome`, `GeneGroups` (random genomes, IVs); `Combatant` and
   `StatBlock.compute` take IVs and training; `StatConfig.training_max`, `training_last_level`
2. `feature/beast-instance`: `BeastInstance` with the training rules and automatic distribution,
   `Collection`
3. `feature/xp-progression`: `XpConfig` (`data/xp_config.tres`), XP curve, `XpRules`, `Progression`,
   `LevelUpResult`
4. `feature/save-system`: `SaveData`, `SaveSerializer`, `SaveStore`, `GameSession` slots, save select
   as the new main scene, starter collection. Team select still shows species until item 5.
5. `feature/team-select-collection`: `TeamMember.beast`, enemy instances in `BattleSetup.resolved`,
   team select picks from the collection, enemy level from the own average
6. `feature/battle-xp`: XP after battle, result panel with level-ups, autosave
7. `feature/collection-screen`: collection screen (details, focus, rename, release), generator and
   allele view in debug builds
8. `feature/progression-balancing`: balance runs with random genomes, at level 5 and with a level gap;
   results in `docs/balance.md`. Decided in the brainstorming for item 8: **measure and log only**.
   `XpConfig` and `StatConfig` are not tuned here; the log names the levers and open points for the
   playtest.
   - `balance.ps1 -RandomGenomes` (`--random-genomes` in `tools/balance_sim.gd`) sets
     `individual_beasts`. The sim resolves the setup before the battle, so every beast gets a random
     genome and the automatic training of its level, and the sim knows the genomes.
   - New measure "IV lead": the share of battles won by the team with the higher IV sum (all nine IVs
     of all members; ties are not counted). It is counted like the level lead in `BalanceStats` and
     reported in one line.
   - Run matrix (default loadouts, trainer `normal`):

     | # | Run | Runs |
     |---|---|---|
     | 1 | Level 5, placeholders | 3 |
     | 2 | Level 5, random genomes | 3 |
     | 3 | Level 8 vs 5 (one win ahead), random genomes | 2 |
     | 4 | Level 15 vs 5 (about three wins ahead), random genomes | 2 |
     | 5 | Level 128, random genomes | 3 |
     | 6 | Level 140 vs 128, random genomes | 2 |

   - The log compares these runs with the final check of the stat balancing (level 128,
     placeholders). It covers win rate per beast, battle length (level 5 against level 128, aim
     within ±20 %), timeouts, level lead and IV lead. It also assesses the coarse stats at level 5
     and whether 3–4 level-ups per win snowball early on.

## 10. Testing

GUT unit tests for every new `core/` unit, in particular:

- **Genome:** allele range (never 8.0, also when `randf()` returns 1.0), IV = floored sum, seeded
  distribution over many genomes (mean IV ≈ 15.5), unknown and new groups.
- **Training:** the invariant over many level-ups, overflow into `banked_points`, focus change, automatic
  distribution including ties and budgets above 189.
- **XP:** curve strictly increasing, several level-ups from one award, cap at 256, `battle_xp` for win,
  loss and draw. A calibration test checks 3–4 level-ups per win at level 5, 1–2 at level 50 and
  350–450 won battles from level 1 to 256 (2v2, equal level).
- **Saving:** lossless round trip, corrupt file, newer schema version, unknown species (raw entry kept
  and written back) and ability ids, out-of-range values. `SaveStore` against a temp directory,
  including the atomic write.
- **Line-ups:** enemy instances stay the same on replay, dummies and `data/battles` use the
  placeholders, own members reference the collection beast.
- **`TeamSelection`:** picking by beast id, duplicate species allowed, enemy level from the own average.
- **Collection screen:** `CollectionSort`, `NicknameRules` and `SaveData.release` / `is_in_team` as
  unit tests; screen tests for rename, focus with banked points, release (refused in the team),
  generator, autosave, and a team select → collection → team select round trip that keeps the enemy
  selection.
- Balance runs with `./scripts/balance.ps1` (with and without `-RandomGenomes`, at level 5 and with a
  level gap). Target: no species clearly dominant or hopeless at level 5. Item 8 measures and logs
  this only (§9); unit tests cover the IV lead in `BalanceStats` and the IV sum of a line-up.
