# Save System Implementation Plan (Cycle 3.2, item 4)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The player's collection lives in one of three save slots (versioned JSON under
`user://saves`), a new game starts with one level 5 beast per species, and the game opens on a save
select screen with New game, Continue and Delete.

**Architecture:** Pure logic in `core/collection/`: `GenomeSerializer` and `BeastSerializer` turn a
genome or beast into JSON-ready data and back, repairing bad values and reporting each repair;
`SaveData` is one slot's content; `SaveSerializer` handles the whole save (schema version, raw entries
of beasts that cannot be loaded, the team); `StarterCollection` builds a new game. In
`battle/session/`: `SaveStore` reads and writes the slot files (atomic write), `SaveSlots` combines
store, serializer and starter collection and reports slot states (`SlotInfo`), and `GameSession`
holds the active slot. A new `SaveSelectScreen` (`ui/save_select/`) becomes the main scene. The team
select still picks species until item 5; it only gets a "Change save" button here.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` §6.2–§6.6, §7.3, §8.1,
§8.2, §9 item 4, §10 (Saving).

---

## Conventions for every task

- Branch: `feature/save-system`, created from `development` in Task 0.
- Tests from the project root in PowerShell (the Bash tool cannot run `.ps1` files):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first and creates `.gd.uid` files next to new
    scripts; commit them). The full suite takes more than 2 minutes: use a long timeout.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, at most 20 public methods
  per file (test functions and `before_each` count), at most 6 returns per function, member order
  (signals, enums, consts, static vars, exports, public vars, private vars, onready vars, functions).
- TDD: run every new test and watch it fail before you write the production code. Report the failure
  you saw.
- LF line endings, tabs, valid UTF-8 (doc comments contain `§`, `·`, `↔`, `–`; write files as UTF-8
  explicitly when using scripts). Commit messages end with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.
- Do not call `push_error` or `push_warning` in code paths that tests exercise on purpose: GUT may
  report them. Warnings of a load go through `SaveSlots.warning_sink`, which tests replace.
- **Tests never touch `user://saves`.** Every test that writes files uses a fresh directory from
  `Fx.temp_dir()` and removes it in `after_each` with `Fx.remove_dir()`. Tests that use the
  `GameSession` autoload replace `GameSession.slots` with slots on such a directory and restore the
  original afterwards.

## Design decisions (made while planning)

- **Abilities are resolved through the species' pool.** A loadout must come from the beast's ability
  pool, so the serializer looks ability ids up in `species.ability_pool`; no global ability catalog is
  needed. Unknown ids, duplicates and entries beyond `BeastSpeciesData.MAX_SPECIALS` are dropped with a
  warning. An empty loadout stays empty (= the species' default loadout, `BeastInstance.get_loadout`).
- **JSON layout** (schema version 1):

  ```json
  {
    "schema_version": 1,
    "created_at": 1766234567,
    "played_at": 1766239999,
    "next_id": 7,
    "team": [1, 2],
    "beasts": [
      {
        "id": 1, "species": "aschmotte", "nickname": "", "level": 5, "xp": 228,
        "training": [0, 0, 0, 0, 0, 4, 0, 0, 0], "focus": 5, "banked_points": 0,
        "loadout": ["dread_whisper", "acid_bite", "dash", "necrotic_dust"],
        "genome": {"stat_hp": [[3.27, false, 6.01, false], ...], ...}
      }
    ]
  }
  ```

  A gene is `[active value, active broken, recessive value, recessive broken]`. `training` is in
  `Stat.Type` order and `focus` is a `Stat.Type` number (append-only enum, so stable). Beasts that
  could not be loaded are written back as their raw entries at the end of `beasts`.
- **Full precision.** `SaveStore` writes with `JSON.stringify(data, "\t", false, true)`; the last
  argument keeps 17 significant digits, so allele values survive exactly (the default precision would
  round 7.99999 up to 8.0).
- **JSON numbers are floats.** Every number is read through `BeastSerializer.to_int`, which accepts
  ints and finite floats and otherwise returns a fallback.
- **Repairs on load (spec §6.4),** each with a warning: level clamped to 1–256; XP clamped to
  `total_xp(level)`–`total_xp(256)`; training made exactly nine values, each 0–`training_max`; focus
  outside the nine stats → the species' first `TrainingRules.focus_order` stat; banked points clamped
  to 0–budget; then `sum(training) + banked` is fitted to `TrainingRules.budget(level)` (surplus off
  the banked points first, then one point at a time off the highest training value; missing points
  are banked); alleles out of 0–`Allele.TOP_VALUE` or not finite are reported (the `Allele` clamps
  them); a stat group with other than `GeneGroups.STAT_GENES` genes is reported; malformed genes are
  skipped. A beast with an unknown species, no id > 0 or a taken id is kept raw. A beast entry that is
  not a dictionary is dropped (it cannot be written back as a beast).
- **Corrupt saves:** `SaveSerializer.from_data` returns null when the data is not a dictionary, the
  schema version is missing, below 1 or newer than `SaveData.SCHEMA_VERSION`, or `beasts` is not a
  list. Unreadable files and invalid JSON give null in `SaveStore.read`. The slot is then "corrupt":
  it can only be deleted (spec §6.4).
- **Atomic write.** `SaveStore.write` writes `slot_<n>.json.tmp` and renames it over `slot_<n>.json`.
  Where a rename is not atomic (it may remove the target before moving the file), a crash can leave
  only the temp file; `SaveStore` then treats the temp file as the slot file (it is the newest
  complete save).
- **Times come from outside `core/`.** `GameSession` passes `int(Time.get_unix_time_from_system())`;
  core code takes `now` as a parameter.
- **Team size of a new game** = the size of the player team in `data/battles/default.tres` (team size
  is never hard-coded). The team is the first beasts in roster order, padded with 0 (empty slot).
- **`SaveSlots` refuses to create a game in a slot that holds a file**, corrupt or not, so a save is
  never overwritten silently.
- **GameSession opens a slot** by setting `active_slot` and `save_data`, clearing `battle_setup` and
  `replay_setup` (they belonged to the previous save), and going to the team select.
- **"Change save"** is added to the team select now (spec §8.3 lists it under item 5) so the player can
  leave a slot in this branch already. The rest of the team select stays as it is.
- **Not in this branch:** autosaves after battles and collection changes (items 5–7 call
  `GameSession.save()`), the team select picking beasts (item 5).

## File map

| File | Change |
|---|---|
| `core/collection/genome_serializer.gd` | **new**: `GenomeSerializer` |
| `core/collection/beast_serializer.gd` | **new**: `BeastSerializer` |
| `core/collection/save_data.gd` | **new**: `SaveData` |
| `core/collection/save_serializer.gd` | **new**: `SaveSerializer` |
| `core/collection/starter_collection.gd` | **new**: `StarterCollection` |
| `battle/session/save_store.gd` | **new**: `SaveStore` |
| `battle/session/slot_info.gd` | **new**: `SlotInfo` |
| `battle/session/save_slots.gd` | **new**: `SaveSlots` |
| `battle/session/game_session.gd` | slots, active slot, new game / continue / delete / save |
| `ui/save_select/save_slot_card.gd` | **new**: `SaveSlotCard` |
| `ui/save_select/save_select_screen.gd`, `.tscn` | **new**: `SaveSelectScreen` |
| `ui/team_select/team_select_screen.gd` | "Change save" button |
| `project.godot` | main scene = save select |
| `tests/helpers/fixtures.gd` | `temp_dir`, `remove_dir`, `json_round_trip` |
| `tests/unit/collection/test_genome_serializer.gd` etc. | **new** tests (listed per task) |
| `tests/ui/test_team_select_flow.gd` | main scene test, Change save test |
| `docs/superpowers/specs/2026-12-20-individual-beasts-design.md`, `ROADMAP.md` | Task 10 |

---

### Task 0: Branch and baseline

**Files:** none

- [ ] **Step 1: Create the branch**

```bash
git checkout development
git checkout -b feature/save-system
```

- [ ] **Step 2: Record the baseline**

Run: `./scripts/test.ps1` → all pass (884). Run: `./scripts/lint.ps1` → no problems.

---

### Task 1: Test helpers and `GenomeSerializer`

**Files:**
- Modify: `tests/helpers/fixtures.gd` (append three helpers)
- Create: `core/collection/genome_serializer.gd`
- Test: `tests/unit/collection/test_genome_serializer.gd`

- [ ] **Step 1: Add the test helpers**

Append to `tests/helpers/fixtures.gd`:

```gdscript


## A fresh, empty directory under user:// for tests that write files. Remove it with
## [method remove_dir] in after_each.
static func temp_dir(prefix: String) -> String:
	var dir := "user://test_%s_%d" % [prefix, Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


## Deletes the files in [param dir] (no subdirectories) and the directory itself.
static func remove_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)


## [param data] after a trip through JSON text, as a save file makes it (numbers become floats).
static func json_round_trip(data: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(data, "", false, true))
```

- [ ] **Step 2: Write the failing test**

`tests/unit/collection/test_genome_serializer.gd`:

```gdscript
extends GutTest
## Tests for GenomeSerializer (Individual beasts spec §6.3, §6.4).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _random_genome() -> Genome:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	return Genome.random(rng)


func test_to_data_lists_genes_as_four_values() -> void:
	var genome := Genome.new()
	var genes: Array[Gene] = [Gene.new(Allele.new(1.5), Allele.new(6.25, true))]
	genome.set_group(&"size", genes)
	assert_eq(GenomeSerializer.to_data(genome), {"size": [[1.5, false, 6.25, true]]})


func test_round_trip_through_json_keeps_every_allele_exactly() -> void:
	var genome := _random_genome()
	var top: Array[Gene] = [Gene.new(Allele.new(Allele.TOP_VALUE), Allele.new(0.0))]
	genome.set_group(&"colour_tone", top)
	var warnings: Array[String] = []
	var data: Variant = Fx.json_round_trip(GenomeSerializer.to_data(genome))
	var loaded := GenomeSerializer.from_data(data, warnings)
	assert_eq(warnings, [] as Array[String])
	assert_eq(loaded.get_group_ids().size(), genome.get_group_ids().size())
	var differences := 0
	for id in genome.get_group_ids():
		var original := genome.get_group(id)
		var copy := loaded.get_group(id)
		for i in original.size():
			if original[i].active.value != copy[i].active.value:
				differences += 1
			if original[i].recessive.value != copy[i].recessive.value:
				differences += 1
	assert_eq(differences, 0)
	assert_eq(loaded.get_ivs(), genome.get_ivs())


func test_broken_flags_survive() -> void:
	var genome := Genome.new()
	var genes: Array[Gene] = [Gene.new(Allele.new(2.0), Allele.new(3.0, true))]
	genome.set_group(&"stat_hp", genes)
	var warnings: Array[String] = []
	var data: Variant = Fx.json_round_trip(GenomeSerializer.to_data(genome))
	var loaded := GenomeSerializer.from_data(data, warnings)
	assert_true(loaded.get_group(&"stat_hp")[0].recessive.broken)
	assert_false(loaded.get_group(&"stat_hp")[0].active.broken)


func test_not_a_dictionary_gives_an_empty_genome_with_warnings() -> void:
	var warnings: Array[String] = []
	var loaded := GenomeSerializer.from_data("nonsense", warnings)
	assert_eq(loaded.get_group_ids().size(), 0)
	assert_gt(warnings.size(), 0)


func test_malformed_genes_are_skipped() -> void:
	var data := _full_data()
	data["stat_speed"] = [[1.0, false, 2.0, false], "bad", [1.0, false]]
	var warnings: Array[String] = []
	var loaded := GenomeSerializer.from_data(data, warnings)
	assert_eq(loaded.get_group(&"stat_speed").size(), 1)
	assert_gt(warnings.size(), 0)


func test_out_of_range_alleles_are_clamped_and_reported() -> void:
	var data := _full_data()
	data["stat_reflex"] = [[9.5, false, -1.0, false], [1, false, 1, false]]
	data["stat_reflex"].append_array([[1, false, 1, false], [1, false, 1, false]])
	var warnings: Array[String] = []
	var loaded := GenomeSerializer.from_data(data, warnings)
	var gene: Gene = loaded.get_group(&"stat_reflex")[0]
	assert_almost_eq(gene.active.value, Allele.TOP_VALUE, 0.0000001)
	assert_eq(gene.recessive.value, 0.0)
	assert_eq(warnings.size(), 2, "one per out-of-range allele")


func test_a_stat_group_with_the_wrong_gene_count_is_reported() -> void:
	var data := _full_data()
	data["stat_hp"] = [[1.0, false, 1.0, false]]
	var warnings: Array[String] = []
	GenomeSerializer.from_data(data, warnings)
	assert_eq(warnings.size(), 1)


func test_unknown_groups_are_kept() -> void:
	var data := _full_data()
	data["shininess"] = [[7.0, false, 0.5, false]]
	var warnings: Array[String] = []
	var loaded := GenomeSerializer.from_data(data, warnings)
	assert_true(loaded.has_group(&"shininess"))
	assert_eq(warnings, [] as Array[String])


## Valid data for every stat group: four genes of [1, false, 1, false].
func _full_data() -> Dictionary:
	var data := {}
	for stat in Stat.all():
		var genes := []
		for i in GeneGroups.STAT_GENES:
			genes.append([1.0, false, 1.0, false])
		data[String(GeneGroups.stat_group(stat))] = genes
	return data
```

- [ ] **Step 3: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_genome_serializer`
Expected: FAIL (parse error: `GenomeSerializer` is not declared).

- [ ] **Step 4: Write the implementation**

`core/collection/genome_serializer.gd`:

```gdscript
class_name GenomeSerializer
extends RefCounted
## Genome ↔ JSON-ready data (Individual beasts spec §6.3, §6.4): a Dictionary from group id to a list
## of genes, each gene [active value, active broken, recessive value, recessive broken].

const GENE_SIZE := 4


static func to_data(genome: Genome) -> Dictionary:
	var data := {}
	for id in genome.get_group_ids():
		var genes := []
		for gene in genome.get_group(id):
			genes.append(
				[gene.active.value, gene.active.broken, gene.recessive.value, gene.recessive.broken]
			)
		data[String(id)] = genes
	return data


## The genome stored in [param data]. Malformed genes are skipped, out-of-range allele values are
## clamped (by Allele), and a stat group without exactly GeneGroups.STAT_GENES genes is reported; each
## problem adds a line to [param warnings]. Unknown groups are kept.
static func from_data(data: Variant, warnings: Array[String]) -> Genome:
	var genome := Genome.new()
	var groups: Dictionary = data if data is Dictionary else {}
	if not data is Dictionary:
		warnings.append("genome is not a dictionary")
	for key in groups:
		var group := String(key)
		var raw_genes: Variant = groups[key]
		var genes: Array[Gene] = []
		if raw_genes is Array:
			for raw in raw_genes:
				var gene := _gene(raw, group, warnings)
				if gene != null:
					genes.append(gene)
		else:
			warnings.append("genome group %s is not a list" % group)
		genome.set_group(StringName(group), genes)
	for stat in Stat.all():
		var id := GeneGroups.stat_group(stat)
		var count := genome.get_group(id).size()
		if count != GeneGroups.STAT_GENES:
			warnings.append(
				"genome group %s has %d genes, expected %d" % [id, count, GeneGroups.STAT_GENES]
			)
	return genome


static func _gene(raw: Variant, group: String, warnings: Array[String]) -> Gene:
	if not raw is Array or raw.size() != GENE_SIZE or not _is_number(raw[0]):
		warnings.append("malformed gene in group %s" % group)
		return null
	if not _is_number(raw[2]):
		warnings.append("malformed gene in group %s" % group)
		return null
	var active := _allele(raw[0], raw[1], group, warnings)
	var recessive := _allele(raw[2], raw[3], group, warnings)
	return Gene.new(active, recessive)


static func _allele(
	value: Variant, broken: Variant, group: String, warnings: Array[String]
) -> Allele:
	var number := float(value)
	if not is_finite(number) or number < 0.0 or number > Allele.TOP_VALUE:
		warnings.append("allele value %s in group %s is out of range" % [value, group])
	return Allele.new(number, broken is bool and broken)


static func _is_number(value: Variant) -> bool:
	return value is int or value is float
```

- [ ] **Step 5: Run it to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_genome_serializer` → PASS (8 tests).

- [ ] **Step 6: Lint and commit**

Run: `./scripts/lint.ps1 -Fix`, then `./scripts/lint.ps1` → no problems.

```bash
git add tests/helpers/fixtures.gd core/collection/genome_serializer.gd core/collection/genome_serializer.gd.uid tests/unit/collection/test_genome_serializer.gd tests/unit/collection/test_genome_serializer.gd.uid
git commit -m "feat: serialize genomes to JSON-ready data

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: `BeastSerializer`

**Files:**
- Create: `core/collection/beast_serializer.gd`
- Test: `tests/unit/collection/test_beast_serializer.gd`

Facts used below: `Fx.species_with_pool(&"pooled", 6, 4)` has abilities `pooled_0` … `pooled_5` and
the default loadout `pooled_0` … `pooled_3`; all base values are 100, so its focus order starts with
HP. XP curve: `total_xp(5) = 228`, `total_xp(256) = 9536061`. Training budget: level 5 → 4, level 50
→ 49.

- [ ] **Step 1: Write the failing test**

`tests/unit/collection/test_beast_serializer.gd`:

```gdscript
extends GutTest
## Tests for BeastSerializer (Individual beasts spec §6.3, §6.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _species: BeastSpeciesData
var _stats: StatConfig
var _xp: XpConfig
var _warnings: Array[String] = []


func before_each() -> void:
	_species = Fx.species_with_pool(&"pooled", 6, 4)
	_stats = StatConfig.new()
	_xp = XpConfig.new()
	_warnings = []


func _beast(level: int) -> BeastInstance:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var beast := BeastInstance.create(_species, level, rng, _stats, _xp)
	beast.id = 3
	return beast


func _load(data: Dictionary) -> BeastInstance:
	return BeastSerializer.from_data(data, {&"pooled": _species}, _stats, _xp, _warnings)


## The saved data of a level-5 beast with [param changes] applied.
func _data(changes: Dictionary = {}) -> Dictionary:
	var data := BeastSerializer.to_data(_beast(5))
	data.merge(changes, true)
	return data


func test_to_data_stores_ids_as_strings() -> void:
	var beast := _beast(5)
	beast.nickname = "Rocky"
	var data := BeastSerializer.to_data(beast)
	assert_eq(data["id"], 3)
	assert_eq(data["species"], "pooled")
	assert_eq(data["nickname"], "Rocky")
	assert_eq(data["level"], 5)
	assert_eq(data["xp"], 228)
	assert_eq(data["loadout"], ["pooled_0", "pooled_1", "pooled_2", "pooled_3"])
	assert_eq(data["training"].size(), 9)
	assert_true(data["genome"] is Dictionary)


func test_round_trip_through_json_keeps_the_beast() -> void:
	var beast := _beast(30)
	beast.nickname = "Spark"
	beast.set_focus(Stat.Type.SPEED, _stats)
	beast.loadout.assign([_species.ability_pool[5], _species.ability_pool[0]])
	var loaded := _load(Fx.json_round_trip(BeastSerializer.to_data(beast)))
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.id, 3)
	assert_same(loaded.species, _species)
	assert_eq(loaded.nickname, "Spark")
	assert_eq(loaded.level, 30)
	assert_eq(loaded.xp, beast.xp)
	assert_eq(loaded.training, beast.training)
	assert_eq(loaded.focus, Stat.Type.SPEED)
	assert_eq(loaded.banked_points, beast.banked_points)
	assert_eq(loaded.loadout, beast.loadout)
	assert_eq(loaded.get_ivs(), beast.get_ivs())


func test_unknown_species_gives_null() -> void:
	assert_null(_load(_data({"species": "gone"})))
	assert_eq(_warnings.size(), 1)


func test_a_missing_or_invalid_id_gives_null() -> void:
	assert_null(_load(_data({"id": 0})))
	assert_null(_load(_data({"id": "seven"})))
	assert_eq(_warnings.size(), 2)


func test_level_is_clamped() -> void:
	var loaded := _load(_data({"level": 300, "xp": 9536061}))
	assert_eq(loaded.level, 256)
	assert_gt(_warnings.size(), 0)


func test_xp_below_the_level_are_raised() -> void:
	var loaded := _load(_data({"xp": 0}))
	assert_eq(loaded.xp, 228)
	assert_eq(_warnings.size(), 1)


func test_xp_above_the_cap_are_lowered() -> void:
	var loaded := _load(_data({"xp": 99999999999}))
	assert_eq(loaded.xp, 9536061)


func test_training_becomes_nine_values_within_the_max() -> void:
	var loaded := _load(_data({"training": [99, 0, 0], "banked_points": 0}))
	assert_eq(loaded.training.size(), 9)
	assert_lte(loaded.training[0], _stats.training_max)
	assert_gt(_warnings.size(), 0)


func test_focus_out_of_range_becomes_the_first_focus_order_stat() -> void:
	var loaded := _load(_data({"focus": 42}))
	assert_eq(loaded.focus, Stat.Type.HP)
	assert_eq(_warnings.size(), 1)


func test_negative_banked_points_become_zero() -> void:
	var loaded := _load(_data({"banked_points": -3}))
	assert_eq(loaded.banked_points, 0)


func test_surplus_training_comes_off_the_banked_points_then_the_highest_value() -> void:
	var training := [10, 0, 0, 0, 0, 0, 0, 0, 0]
	var loaded := _load(_data({"training": training, "banked_points": 2}))
	assert_eq(loaded.banked_points, 0)
	assert_eq(loaded.training[Stat.Type.HP], 4, "level 5: budget 4")


func test_missing_training_points_are_banked() -> void:
	var data := BeastSerializer.to_data(_beast(50))
	data["training"] = [0, 0, 0, 0, 0, 0, 0, 0, 0]
	data["banked_points"] = 0
	var loaded := _load(data)
	assert_eq(loaded.banked_points, 49)
	assert_eq(_warnings.size(), 1)


func test_loadout_drops_unknown_duplicate_and_extra_entries() -> void:
	var loadout := ["pooled_1", "nope", "pooled_1", "pooled_2", "pooled_3", "pooled_4", "pooled_5"]
	var loaded := _load(_data({"loadout": loadout}))
	var ids := loaded.loadout.map(func(a: AbilityData) -> StringName: return a.id)
	assert_eq(ids, [&"pooled_1", &"pooled_2", &"pooled_3", &"pooled_4"])
	assert_eq(_warnings.size(), 3)


func test_an_empty_loadout_stays_the_default() -> void:
	var loaded := _load(_data({"loadout": []}))
	assert_true(loaded.loadout.is_empty())
	assert_eq(loaded.get_loadout(), _species.specials)


func test_a_nickname_that_is_not_text_becomes_empty() -> void:
	assert_eq(_load(_data({"nickname": 12})).nickname, "")


func test_to_int_accepts_ints_and_finite_floats() -> void:
	assert_eq(BeastSerializer.to_int(5, -1), 5)
	assert_eq(BeastSerializer.to_int(5.0, -1), 5)
	assert_eq(BeastSerializer.to_int("5", -1), -1)
	assert_eq(BeastSerializer.to_int(null, -1), -1)
	assert_eq(BeastSerializer.to_int(INF, -1), -1)
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_beast_serializer`
Expected: FAIL (parse error: `BeastSerializer` is not declared).

- [ ] **Step 3: Write the implementation**

`core/collection/beast_serializer.gd`:

```gdscript
class_name BeastSerializer
extends RefCounted
## BeastInstance ↔ JSON-ready Dictionary (Individual beasts spec §6.3, §6.4). Loading repairs every
## value the beast's rules depend on and adds a line per repair to a warnings list. An entry that
## cannot become a beast (unknown species, no id > 0) gives null; the caller keeps it raw.


static func to_data(beast: BeastInstance) -> Dictionary:
	var loadout := []
	for ability in beast.loadout:
		loadout.append(String(ability.id))
	return {
		"id": beast.id,
		"species": String(beast.species.id),
		"nickname": beast.nickname,
		"level": beast.level,
		"xp": beast.xp,
		"training": Array(beast.training),
		"focus": beast.focus,
		"banked_points": beast.banked_points,
		"loadout": loadout,
		"genome": GenomeSerializer.to_data(beast.genome),
	}


## The beast stored in [param data], or null when its species is not in [param species_by_id]
## (StringName id -> BeastSpeciesData) or it has no id > 0. Every repaired value adds a line to
## [param warnings].
static func from_data(
	data: Dictionary,
	species_by_id: Dictionary,
	stat_config: StatConfig,
	xp_config: XpConfig,
	warnings: Array[String],
) -> BeastInstance:
	var species_id := StringName(str(data.get("species", "")))
	var species: BeastSpeciesData = species_by_id.get(species_id)
	if species == null:
		warnings.append("unknown species '%s'" % species_id)
		return null
	var beast_id := to_int(data.get("id"), 0)
	if beast_id <= 0:
		warnings.append("a %s without a valid id" % species_id)
		return null
	var beast := BeastInstance.new()
	beast.id = beast_id
	beast.species = species
	var nickname: Variant = data.get("nickname", "")
	beast.nickname = nickname if nickname is String else ""
	var label := "beast %d" % beast_id
	beast.level = _read_int(
		data, "level", StatFormula.MIN_LEVEL, StatFormula.MAX_LEVEL, label, warnings
	)
	var lowest_xp := XpRules.total_xp(beast.level, xp_config)
	var highest_xp := XpRules.total_xp(StatFormula.MAX_LEVEL, xp_config)
	beast.xp = _read_int(data, "xp", lowest_xp, highest_xp, label, warnings)
	_read_training(beast, data, stat_config, label, warnings)
	_read_loadout(beast, data.get("loadout", []), label, warnings)
	var genome_warnings: Array[String] = []
	beast.genome = GenomeSerializer.from_data(data.get("genome"), genome_warnings)
	for warning in genome_warnings:
		warnings.append("%s: %s" % [label, warning])
	return beast


## [param raw] as an int when it is an int or a finite float (JSON numbers are floats); else
## [param fallback].
static func to_int(raw: Variant, fallback: int) -> int:
	if (raw is int or raw is float) and is_finite(float(raw)):
		return int(raw)
	return fallback


## data[key] as an int clamped to low..high; a missing, non-numeric or out-of-range value adds a
## warning.
static func _read_int(
	data: Dictionary, key: String, low: int, high: int, label: String, warnings: Array[String]
) -> int:
	var raw: Variant = data.get(key)
	var value := to_int(raw, low)
	var clamped := clampi(value, low, high)
	if not (raw is int or raw is float) or clamped != value:
		warnings.append("%s: %s %s replaced by %d" % [label, key, raw, clamped])
	return clamped


static func _read_training(
	beast: BeastInstance,
	data: Dictionary,
	config: StatConfig,
	label: String,
	warnings: Array[String],
) -> void:
	var raw: Variant = data.get("training")
	var values: Array = raw if raw is Array else []
	if values.size() != Stat.Type.size():
		warnings.append(
			"%s: training has %d values, expected %d" % [label, values.size(), Stat.Type.size()]
		)
	for stat in Stat.all():
		var value: int = to_int(values[stat], 0) if stat < values.size() else 0
		beast.training[stat] = clampi(value, 0, config.training_max)
		if beast.training[stat] != value:
			warnings.append("%s: training value %d clamped" % [label, value])
	var focus := to_int(data.get("focus"), -1)
	if focus < 0 or focus >= Stat.Type.size():
		warnings.append("%s: focus %s replaced" % [label, data.get("focus")])
		focus = TrainingRules.focus_order(beast.species)[0]
	beast.focus = focus
	var budget := TrainingRules.budget(beast.level, config)
	beast.banked_points = _read_int(data, "banked_points", 0, budget, label, warnings)
	_fit_to_budget(beast, budget, label, warnings)


## Makes sum(training) + banked_points equal [param budget] (spec §6.4): surplus points come off the
## banked points first, then one at a time off the highest training value; missing points are
## banked.
static func _fit_to_budget(
	beast: BeastInstance, budget: int, label: String, warnings: Array[String]
) -> void:
	var spent := 0
	for value in beast.training:
		spent += value
	var surplus := spent + beast.banked_points - budget
	if surplus == 0:
		return
	warnings.append("%s: training does not match the level (%+d points)" % [label, surplus])
	if surplus < 0:
		beast.banked_points -= surplus
		return
	var from_bank := mini(surplus, beast.banked_points)
	beast.banked_points -= from_bank
	surplus -= from_bank
	while surplus > 0:
		var highest := 0
		for stat in Stat.all():
			if beast.training[stat] > beast.training[highest]:
				highest = stat
		beast.training[highest] -= 1
		surplus -= 1


static func _read_loadout(
	beast: BeastInstance, raw: Variant, label: String, warnings: Array[String]
) -> void:
	if not raw is Array:
		warnings.append("%s: loadout is not a list" % label)
		return
	for raw_id in raw:
		var ability := _pool_ability(beast.species, str(raw_id))
		var full := beast.loadout.size() >= BeastSpeciesData.MAX_SPECIALS
		if ability == null or full or beast.loadout.has(ability):
			warnings.append("%s: loadout entry '%s' dropped" % [label, raw_id])
		else:
			beast.loadout.append(ability)


static func _pool_ability(species: BeastSpeciesData, ability_id: String) -> AbilityData:
	for ability in species.ability_pool:
		if String(ability.id) == ability_id:
			return ability
	return null
```

Notes for the test expectations: in `test_level_is_clamped` the clamp gives one warning for the level
and none for the XP (9536061 is the cap of level 256). In
`test_surplus_training_comes_off_the_banked_points_then_the_highest_value`, training 10 + banked 2
against budget 4 is a surplus of 8: 2 come off the banked points, 6 off HP (10 → 4). In
`test_loadout_drops_unknown_duplicate_and_extra_entries` the three warnings are `nope`, the second
`pooled_1` and `pooled_5` (the loadout is full after four).

- [ ] **Step 4: Run it to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_beast_serializer` → PASS (16 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1 -Fix`, then `./scripts/lint.ps1` → no problems.

```bash
git add core/collection/beast_serializer.gd core/collection/beast_serializer.gd.uid tests/unit/collection/test_beast_serializer.gd tests/unit/collection/test_beast_serializer.gd.uid
git commit -m "feat: serialize beasts and repair bad values on load

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: `SaveData` and `SaveSerializer`

**Files:**
- Create: `core/collection/save_data.gd`, `core/collection/save_serializer.gd`
- Test: `tests/unit/collection/test_save_serializer.gd`

- [ ] **Step 1: Write the failing test**

`tests/unit/collection/test_save_serializer.gd`:

```gdscript
extends GutTest
## Tests for SaveData and SaveSerializer (Individual beasts spec §6.2–§6.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _species: BeastSpeciesData
var _stats: StatConfig
var _xp: XpConfig
var _warnings: Array[String] = []


func before_each() -> void:
	_species = Fx.species_with_pool(&"pooled", 6, 4)
	_stats = StatConfig.new()
	_xp = XpConfig.new()
	_warnings = []


## A save with beasts 1 (level 5) and 2 (level 12), a released beast 3, team [2, 1].
func _save() -> SaveData:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var save := SaveData.new()
	save.created_at = 1000
	save.played_at = 2000
	for level in [5, 12, 7]:
		save.collection.add(BeastInstance.create(_species, level, rng, _stats, _xp))
	save.collection.remove(3)
	save.team.assign([2, 1])
	return save


func _load(data: Variant) -> SaveData:
	return SaveSerializer.from_data(data, {&"pooled": _species}, _stats, _xp, _warnings)


func test_highest_level() -> void:
	assert_eq(SaveData.new().get_highest_level(), 0)
	assert_eq(_save().get_highest_level(), 12)


func test_to_data_writes_the_schema_and_the_beasts() -> void:
	var data := SaveSerializer.to_data(_save())
	assert_eq(data["schema_version"], SaveData.SCHEMA_VERSION)
	assert_eq(data["created_at"], 1000)
	assert_eq(data["played_at"], 2000)
	assert_eq(data["next_id"], 4)
	assert_eq(data["team"], [2, 1])
	assert_eq(data["beasts"].size(), 2)


func test_round_trip_through_json_keeps_the_save() -> void:
	var save := _save()
	var loaded := _load(Fx.json_round_trip(SaveSerializer.to_data(save)))
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.created_at, 1000)
	assert_eq(loaded.played_at, 2000)
	assert_eq(loaded.collection.size(), 2)
	assert_eq(loaded.collection.get_next_id(), 4, "released ids stay used")
	assert_eq(loaded.team, [2, 1] as Array[int])
	assert_eq(loaded.collection.find(2).level, 12)
	assert_eq(loaded.collection.find(1).get_ivs(), save.collection.find(1).get_ivs())


func test_data_that_is_not_a_save_is_corrupt() -> void:
	assert_null(_load("text"))
	assert_null(_load({"beasts": []}), "no schema version")
	assert_null(_load({"schema_version": 0, "beasts": []}))
	assert_null(_load({"schema_version": 1, "beasts": "none"}))


func test_a_newer_schema_is_refused() -> void:
	var data := SaveSerializer.to_data(_save())
	data["schema_version"] = SaveData.SCHEMA_VERSION + 1
	assert_null(_load(data))
	assert_gt(_warnings.size(), 0)


func test_a_beast_of_an_unknown_species_is_kept_raw_and_written_back() -> void:
	var data := SaveSerializer.to_data(_save())
	var stranger := {"id": 9, "species": "gone", "level": 40}
	data["beasts"].append(stranger)
	var loaded := _load(data)
	assert_eq(loaded.collection.size(), 2)
	assert_eq(loaded.unloaded_beasts, [stranger] as Array[Dictionary])
	var written: Array = SaveSerializer.to_data(loaded)["beasts"]
	assert_eq(written.size(), 3)
	assert_eq(written[2], stranger)


func test_a_beast_with_a_taken_id_is_kept_raw() -> void:
	var data := SaveSerializer.to_data(_save())
	var copy: Dictionary = data["beasts"][0].duplicate(true)
	data["beasts"].append(copy)
	var loaded := _load(data)
	assert_eq(loaded.collection.size(), 2)
	assert_eq(loaded.unloaded_beasts.size(), 1)
	assert_gt(_warnings.size(), 0)


func test_an_entry_that_is_not_a_dictionary_is_dropped() -> void:
	var data := SaveSerializer.to_data(_save())
	data["beasts"].append("junk")
	var loaded := _load(data)
	assert_eq(loaded.collection.size(), 2)
	assert_eq(loaded.unloaded_beasts.size(), 0)
	assert_eq(_warnings.size(), 1)


func test_team_ids_not_in_the_collection_become_empty_slots() -> void:
	var data := SaveSerializer.to_data(_save())
	data["team"] = [2, 77, "x"]
	var loaded := _load(data)
	assert_eq(loaded.team, [2, 0, 0] as Array[int])
	assert_eq(_warnings.size(), 2)
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_save_serializer`
Expected: FAIL (parse error: `SaveData` is not declared).

- [ ] **Step 3: Write `SaveData`**

`core/collection/save_data.gd`:

```gdscript
class_name SaveData
extends RefCounted
## The content of one save slot (Individual beasts spec §6.2): the collection, the last own team and
## the raw entries of beasts that could not be loaded, which are written back unchanged.

## Format version of new saves; SaveSerializer refuses newer ones.
const SCHEMA_VERSION := 1

## Unix time of the new game.
var created_at := 0
## Unix time of the last save.
var played_at := 0
var collection := Collection.new()
## The last own team: beast ids in slot order, 0 = empty slot.
var team: Array[int] = []
## Raw entries of beasts that could not be loaded (unknown species, bad or taken id).
var unloaded_beasts: Array[Dictionary] = []


## The highest level in the collection; 0 when it is empty.
func get_highest_level() -> int:
	var highest := 0
	for beast in collection.get_beasts():
		highest = maxi(highest, beast.level)
	return highest
```

- [ ] **Step 4: Write `SaveSerializer`**

`core/collection/save_serializer.gd`:

```gdscript
class_name SaveSerializer
extends RefCounted
## SaveData ↔ JSON-ready Dictionary (Individual beasts spec §6.3, §6.4). The layout is documented in
## docs/superpowers/plans/2026-12-20-save-system.md ("JSON layout").


static func to_data(save: SaveData) -> Dictionary:
	var beasts := []
	for beast in save.collection.get_beasts():
		beasts.append(BeastSerializer.to_data(beast))
	for raw in save.unloaded_beasts:
		beasts.append(raw.duplicate(true))
	return {
		"schema_version": SaveData.SCHEMA_VERSION,
		"created_at": save.created_at,
		"played_at": save.played_at,
		"next_id": save.collection.get_next_id(),
		"team": Array(save.team),
		"beasts": beasts,
	}


## The save stored in [param data], or null when it is not a save this version can read: not a
## Dictionary, a schema version that is missing, below 1 or newer than SaveData.SCHEMA_VERSION, or no
## list of beasts. Beasts that cannot be loaded are kept raw; every problem adds a line to
## [param warnings].
static func from_data(
	data: Variant,
	species_by_id: Dictionary,
	stat_config: StatConfig,
	xp_config: XpConfig,
	warnings: Array[String],
) -> SaveData:
	if not data is Dictionary:
		warnings.append("the save is not a dictionary")
		return null
	var version := BeastSerializer.to_int(data.get("schema_version"), 0)
	if version < 1 or version > SaveData.SCHEMA_VERSION:
		warnings.append("unsupported schema version %s" % data.get("schema_version"))
		return null
	var beasts: Variant = data.get("beasts")
	if not beasts is Array:
		warnings.append("the save has no list of beasts")
		return null
	var save := SaveData.new()
	save.created_at = BeastSerializer.to_int(data.get("created_at"), 0)
	save.played_at = BeastSerializer.to_int(data.get("played_at"), 0)
	save.collection = Collection.new(BeastSerializer.to_int(data.get("next_id"), 1))
	for raw in beasts:
		_load_beast(save, raw, species_by_id, stat_config, xp_config, warnings)
	_load_team(save, data.get("team", []), warnings)
	return save


static func _load_beast(
	save: SaveData,
	raw: Variant,
	species_by_id: Dictionary,
	stat_config: StatConfig,
	xp_config: XpConfig,
	warnings: Array[String],
) -> void:
	if not raw is Dictionary:
		warnings.append("a beast entry is not a dictionary and is dropped")
		return
	var beast := BeastSerializer.from_data(raw, species_by_id, stat_config, xp_config, warnings)
	if beast != null and save.collection.add(beast) == 0:
		warnings.append("beast %d: the id is already taken" % beast.id)
		beast = null
	if beast == null:
		save.unloaded_beasts.append(raw.duplicate(true))


static func _load_team(save: SaveData, raw: Variant, warnings: Array[String]) -> void:
	var ids: Array = raw if raw is Array else []
	for raw_id in ids:
		var beast_id := BeastSerializer.to_int(raw_id, 0)
		if beast_id != 0 and save.collection.find(beast_id) == null:
			warnings.append("team beast %s is not in the collection" % raw_id)
			beast_id = 0
		elif beast_id == 0 and not (raw_id is int or raw_id is float):
			warnings.append("team entry %s is not an id" % raw_id)
		save.team.append(beast_id)
```

- [ ] **Step 5: Run it to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_save_serializer` → PASS (9 tests).

- [ ] **Step 6: Lint and commit**

Run: `./scripts/lint.ps1 -Fix`, then `./scripts/lint.ps1` → no problems.

```bash
git add core/collection/save_data.gd core/collection/save_data.gd.uid core/collection/save_serializer.gd core/collection/save_serializer.gd.uid tests/unit/collection/test_save_serializer.gd tests/unit/collection/test_save_serializer.gd.uid
git commit -m "feat: add SaveData and the save serializer

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: `StarterCollection`

**Files:**
- Create: `core/collection/starter_collection.gd`
- Test: `tests/unit/collection/test_starter_collection.gd`

- [ ] **Step 1: Write the failing test**

`tests/unit/collection/test_starter_collection.gd`:

```gdscript
extends GutTest
## Tests for StarterCollection (Individual beasts spec §6.6).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _create(roster: Array, team_size: int) -> SaveData:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	return StarterCollection.create_save(
		roster, team_size, 5000, rng, StatConfig.new(), XpConfig.new()
	)


func _roster() -> Array:
	var first := Fx.species_with_pool(&"first", 6, 4)
	var dummy := Fx.dummy_species()
	var second := Fx.species_with_pool(&"second", 6, 4)
	return [first, dummy, second]


func test_one_beast_per_species_at_the_starter_level() -> void:
	var save := _create(_roster(), 2)
	var beasts := save.collection.get_beasts()
	assert_eq(beasts.size(), 2, "the training dummy is skipped")
	assert_eq(beasts[0].species.id, &"first")
	assert_eq(beasts[1].species.id, &"second")
	assert_eq(beasts[0].id, 1)
	assert_eq(beasts[1].id, 2)
	for beast in beasts:
		assert_eq(beast.level, XpConfig.new().starter_level)
		assert_eq(beast.xp, XpRules.total_xp(beast.level, XpConfig.new()))


func test_the_team_is_the_first_beasts() -> void:
	assert_eq(_create(_roster(), 1).team, [1] as Array[int])
	assert_eq(_create(_roster(), 2).team, [1, 2] as Array[int])


func test_a_team_larger_than_the_collection_gets_empty_slots() -> void:
	assert_eq(_create(_roster(), 3).team, [1, 2, 0] as Array[int])


func test_times_are_now() -> void:
	var save := _create(_roster(), 2)
	assert_eq(save.created_at, 5000)
	assert_eq(save.played_at, 5000)


func test_the_real_roster_gives_six_beasts() -> void:
	var save := _create(Roster.load_species(), 2)
	assert_eq(save.collection.size(), 6)
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_starter_collection`
Expected: FAIL (parse error: `StarterCollection` is not declared).

- [ ] **Step 3: Write the implementation**

`core/collection/starter_collection.gd`:

```gdscript
class_name StarterCollection
extends RefCounted
## The save of a new game (Individual beasts spec §6.6): one beast per roster species (training
## dummies excluded) at XpConfig.starter_level, the first of them as the own team.


## A new save created at [param now] (Unix time). [param roster]: BeastSpeciesData in roster order;
## the own team gets the first [param team_size] beasts, padded with 0 (empty slots).
static func create_save(
	roster: Array,
	team_size: int,
	now: int,
	rng: RandomNumberGenerator,
	stat_config: StatConfig,
	xp_config: XpConfig,
) -> SaveData:
	var save := SaveData.new()
	save.created_at = now
	save.played_at = now
	for species: BeastSpeciesData in roster:
		if species.training_dummy:
			continue
		var beast := BeastInstance.create(
			species, xp_config.starter_level, rng, stat_config, xp_config
		)
		save.collection.add(beast)
	var beasts := save.collection.get_beasts()
	for slot in team_size:
		save.team.append(beasts[slot].id if slot < beasts.size() else 0)
	return save
```

- [ ] **Step 4: Run it to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_starter_collection` → PASS (5 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1` → no problems.

```bash
git add core/collection/starter_collection.gd core/collection/starter_collection.gd.uid tests/unit/collection/test_starter_collection.gd tests/unit/collection/test_starter_collection.gd.uid
git commit -m "feat: build the starter collection of a new game

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: `SaveStore`

**Files:**
- Create: `battle/session/save_store.gd`
- Test: `tests/battle/test_save_store.gd`

- [ ] **Step 1: Write the failing test**

`tests/battle/test_save_store.gd`:

```gdscript
extends GutTest
## Tests for SaveStore (Individual beasts spec §6.3): slot files, atomic writes, broken files.

const Fx = preload("res://tests/helpers/fixtures.gd")

var _dir := ""
var _store: SaveStore


func before_each() -> void:
	_dir = Fx.temp_dir("save_store")
	_store = SaveStore.new(_dir)


func after_each() -> void:
	Fx.remove_dir(_dir)


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_slot_paths() -> void:
	assert_eq(_store.slot_path(1), _dir.path_join("slot_1.json"))
	assert_eq(_store.slot_path(3), _dir.path_join("slot_3.json"))
	assert_eq(SaveStore.SLOT_COUNT, 3)
	assert_eq(SaveStore.new().slot_path(2), "user://saves/slot_2.json")


func test_an_empty_slot_has_no_save() -> void:
	assert_false(_store.has_save(1))
	assert_null(_store.read(1))


func test_write_then_read() -> void:
	assert_eq(_store.write(2, {"a": 1, "b": [true, "x"]}), OK)
	assert_true(_store.has_save(2))
	assert_eq(_store.read(2), {"a": 1.0, "b": [true, "x"]})


func test_write_creates_the_directory() -> void:
	var nested := _dir.path_join("deeper")
	var store := SaveStore.new(nested)
	assert_eq(store.write(1, {"a": 1}), OK)
	assert_true(store.has_save(1))
	Fx.remove_dir(nested)


func test_write_replaces_an_existing_save_and_leaves_no_temp_file() -> void:
	_store.write(1, {"round": 1})
	assert_eq(_store.write(1, {"round": 2}), OK)
	assert_eq(_store.read(1), {"round": 2.0})
	assert_false(FileAccess.file_exists(_store.slot_path(1) + SaveStore.TEMP_SUFFIX))


func test_floats_keep_full_precision() -> void:
	_store.write(1, {"value": 7.99990000000001})
	assert_eq(_store.read(1)["value"], 7.99990000000001)


func test_invalid_json_reads_as_null() -> void:
	_write_text(_store.slot_path(1), "{not json")
	assert_true(_store.has_save(1))
	assert_null(_store.read(1))


func test_json_that_is_not_an_object_reads_as_null() -> void:
	_write_text(_store.slot_path(1), "[1, 2]")
	assert_null(_store.read(1))


func test_an_empty_file_reads_as_null() -> void:
	_write_text(_store.slot_path(1), "")
	assert_null(_store.read(1))


func test_a_left_over_temp_file_becomes_the_save() -> void:
	_write_text(_store.slot_path(2) + SaveStore.TEMP_SUFFIX, "{\"saved\": true}")
	assert_true(_store.has_save(2))
	assert_eq(_store.read(2), {"saved": true})
	assert_false(FileAccess.file_exists(_store.slot_path(2) + SaveStore.TEMP_SUFFIX))


func test_delete_removes_the_save() -> void:
	_store.write(3, {"a": 1})
	assert_eq(_store.delete(3), OK)
	assert_false(_store.has_save(3))
	assert_eq(_store.delete(3), OK, "nothing to delete is fine")
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_save_store`
Expected: FAIL (parse error: `SaveStore` is not declared).

- [ ] **Step 3: Write the implementation**

`battle/session/save_store.gd`:

```gdscript
class_name SaveStore
extends RefCounted
## The save files (Individual beasts spec §6.3): one JSON file per slot in a directory (default
## user://saves). A write goes to a temp file that then replaces the slot file, so a crash while
## saving never leaves a half-written save. Knows files and JSON only, not the save format.

const DEFAULT_DIR := "user://saves"
const SLOT_COUNT := 3
const TEMP_SUFFIX := ".tmp"

var _dir: String


func _init(directory: String = DEFAULT_DIR) -> void:
	_dir = directory


## The file of slot [param slot] (1..SLOT_COUNT).
func slot_path(slot: int) -> String:
	assert(slot >= 1 and slot <= SLOT_COUNT, "Unknown save slot %d" % slot)
	return _dir.path_join("slot_%d.json" % slot)


func has_save(slot: int) -> bool:
	_recover(slot)
	return FileAccess.file_exists(slot_path(slot))


## The content of slot [param slot] as a Dictionary, or null when the file is missing, unreadable,
## not valid JSON or not a JSON object.
func read(slot: int) -> Variant:
	if not has_save(slot):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(slot_path(slot))) != OK:
		return null
	return json.data if json.data is Dictionary else null


## Writes [param data] to slot [param slot]: into a temp file with full float precision, which then
## replaces the slot file. OK or the error.
func write(slot: int, data: Dictionary) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(_dir)
	if error != OK:
		return error
	var path := slot_path(slot)
	var temp := path + TEMP_SUFFIX
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t", false, true))
	file.close()
	return DirAccess.rename_absolute(temp, path)


## Deletes slot [param slot] (and a left-over temp file); OK when there is nothing to delete.
func delete(slot: int) -> Error:
	var temp := slot_path(slot) + TEMP_SUFFIX
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	if not FileAccess.file_exists(slot_path(slot)):
		return OK
	return DirAccess.remove_absolute(slot_path(slot))


## A temp file without its slot file is a write that stopped after the old file was removed (a
## rename may remove the target before moving): the temp file is the newest save, so it becomes the
## slot file.
func _recover(slot: int) -> void:
	var path := slot_path(slot)
	var temp := path + TEMP_SUFFIX
	if not FileAccess.file_exists(path) and FileAccess.file_exists(temp):
		DirAccess.rename_absolute(temp, path)
```

- [ ] **Step 4: Run it to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_save_store` → PASS (11 tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1` → no problems.

```bash
git add battle/session/save_store.gd battle/session/save_store.gd.uid tests/battle/test_save_store.gd tests/battle/test_save_store.gd.uid
git commit -m "feat: add SaveStore with atomic slot files

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: `SlotInfo` and `SaveSlots`

**Files:**
- Create: `battle/session/slot_info.gd`, `battle/session/save_slots.gd`
- Test: `tests/battle/test_save_slots.gd`

- [ ] **Step 1: Write the failing test**

`tests/battle/test_save_slots.gd`:

```gdscript
extends GutTest
## Tests for SaveSlots and SlotInfo (Individual beasts spec §6.3–§6.6, §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _dir := ""
var _slots: SaveSlots
var _warnings: Array[String] = []


func before_each() -> void:
	_dir = Fx.temp_dir("save_slots")
	_warnings = []
	_slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_species(), StatConfig.new(), XpConfig.new()
	)
	_slots.warning_sink = func(text: String) -> void: _warnings.append(text)


func after_each() -> void:
	Fx.remove_dir(_dir)


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	return rng


func test_an_empty_slot() -> void:
	var info := _slots.get_info(1)
	assert_eq(info.slot, 1)
	assert_eq(info.state, SlotInfo.State.EMPTY)
	assert_null(_slots.load_save(1))
	assert_eq(_warnings, [] as Array[String])


func test_create_writes_a_new_game() -> void:
	var save := _slots.create(2, 2, 7000, _rng())
	assert_not_null(save)
	assert_eq(save.collection.size(), 6)
	assert_eq(save.team.size(), 2)
	var info := _slots.get_info(2)
	assert_eq(info.state, SlotInfo.State.OK)
	assert_eq(info.beast_count, 6)
	assert_eq(info.highest_level, 5)
	assert_eq(info.played_at, 7000)


func test_create_refuses_a_slot_that_holds_a_file() -> void:
	_slots.create(1, 2, 7000, _rng())
	assert_null(_slots.create(1, 2, 8000, _rng()))
	assert_eq(_slots.get_info(1).played_at, 7000)


func test_load_returns_what_was_written() -> void:
	var save := _slots.create(1, 2, 7000, _rng())
	var loaded := _slots.load_save(1)
	assert_eq(loaded.collection.size(), save.collection.size())
	assert_eq(loaded.collection.find(1).get_ivs(), save.collection.find(1).get_ivs())
	assert_eq(loaded.team, save.team)


func test_write_sets_played_at() -> void:
	var save := _slots.create(1, 2, 7000, _rng())
	save.collection.find(1).nickname = "Ash"
	assert_eq(_slots.write(1, save, 9000), OK)
	assert_eq(save.played_at, 9000)
	var loaded := _slots.load_save(1)
	assert_eq(loaded.played_at, 9000)
	assert_eq(loaded.collection.find(1).nickname, "Ash")


func test_a_corrupt_slot() -> void:
	var file := FileAccess.open(_slots.store.slot_path(3), FileAccess.WRITE)
	file.store_string("{\"schema_version\": 99, \"beasts\": []}")
	file.close()
	assert_eq(_slots.get_info(3).state, SlotInfo.State.CORRUPT)
	assert_null(_slots.load_save(3))
	assert_gt(_warnings.size(), 0, "load warnings go to the sink")
	assert_null(_slots.create(3, 2, 7000, _rng()), "never overwritten silently")


func test_delete() -> void:
	_slots.create(2, 2, 7000, _rng())
	assert_eq(_slots.delete(2), OK)
	assert_eq(_slots.get_info(2).state, SlotInfo.State.EMPTY)
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_save_slots`
Expected: FAIL (parse error: `SaveSlots` is not declared).

- [ ] **Step 3: Write `SlotInfo`**

`battle/session/slot_info.gd`:

```gdscript
class_name SlotInfo
extends RefCounted
## What the save select screen shows for one slot (Individual beasts spec §8.2).

enum State { EMPTY, OK, CORRUPT }

## 1..SaveStore.SLOT_COUNT.
var slot := 0
var state := State.EMPTY
## Only for OK slots:
var beast_count := 0
var highest_level := 0
## Unix time of the last save.
var played_at := 0
```

- [ ] **Step 4: Write `SaveSlots`**

`battle/session/save_slots.gd`:

```gdscript
class_name SaveSlots
extends RefCounted
## Loads, creates, writes and deletes the saves of the slots (Individual beasts spec §6.3–§6.6):
## SaveStore for the files, SaveSerializer for the format, StarterCollection for new games.

var store: SaveStore
## Called with each load warning; push_warning by default. Tests replace it.
var warning_sink: Callable
var _roster: Array[BeastSpeciesData] = []
var _species_by_id := {}
var _stat_config: StatConfig
var _xp_config: XpConfig


func _init(
	save_store: SaveStore,
	roster: Array[BeastSpeciesData],
	stat_config: StatConfig,
	xp_config: XpConfig,
) -> void:
	store = save_store
	_roster = roster
	for species in roster:
		_species_by_id[species.id] = species
	_stat_config = stat_config
	_xp_config = xp_config
	warning_sink = _push_warning


## The state and summary of slot [param slot].
func get_info(slot: int) -> SlotInfo:
	var info := SlotInfo.new()
	info.slot = slot
	if not store.has_save(slot):
		info.state = SlotInfo.State.EMPTY
		return info
	var save := load_save(slot)
	if save == null:
		info.state = SlotInfo.State.CORRUPT
		return info
	info.state = SlotInfo.State.OK
	info.beast_count = save.collection.size()
	info.highest_level = save.get_highest_level()
	info.played_at = save.played_at
	return info


## The save in slot [param slot], or null when it is empty or corrupt. Load warnings go to
## [member warning_sink].
func load_save(slot: int) -> SaveData:
	if not store.has_save(slot):
		return null
	var warnings: Array[String] = []
	var save := SaveSerializer.from_data(
		store.read(slot), _species_by_id, _stat_config, _xp_config, warnings
	)
	for warning in warnings:
		warning_sink.call("Save slot %d: %s" % [slot, warning])
	return save


## A new game in slot [param slot] (spec §6.6) with an own team of [param team_size], written at
## once. Null when the slot holds a file (a save is never overwritten silently) or writing failed.
func create(
	slot: int, team_size: int, now: int, rng: RandomNumberGenerator
) -> SaveData:
	if store.has_save(slot):
		return null
	var save := StarterCollection.create_save(
		_roster, team_size, now, rng, _stat_config, _xp_config
	)
	return save if write(slot, save, now) == OK else null


## Writes [param save] to slot [param slot] with played_at = [param now].
func write(slot: int, save: SaveData, now: int) -> Error:
	save.played_at = now
	return store.write(slot, SaveSerializer.to_data(save))


func delete(slot: int) -> Error:
	return store.delete(slot)


func _push_warning(text: String) -> void:
	push_warning(text)
```

- [ ] **Step 5: Run it to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_save_slots` → PASS (7 tests).

- [ ] **Step 6: Lint and commit**

Run: `./scripts/lint.ps1 -Fix`, then `./scripts/lint.ps1` → no problems.

```bash
git add battle/session/slot_info.gd battle/session/slot_info.gd.uid battle/session/save_slots.gd battle/session/save_slots.gd.uid tests/battle/test_save_slots.gd tests/battle/test_save_slots.gd.uid
git commit -m "feat: add SaveSlots with slot states

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: `GameSession` plays a slot

**Files:**
- Modify: `battle/session/game_session.gd`
- Test: `tests/battle/test_game_session_saves.gd` (new)

- [ ] **Step 1: Write the failing test**

`tests/battle/test_game_session_saves.gd`:

```gdscript
extends GutTest
## Tests for the save slot side of the GameSession autoload (Individual beasts spec §6.5, §7.3).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _dir := ""
var _original_slots: SaveSlots
var _targets := []


func before_each() -> void:
	_dir = Fx.temp_dir("session")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_species(), StatConfig.new(), XpConfig.new()
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	_targets = []
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func test_the_autoload_uses_the_real_save_directory() -> void:
	assert_eq(_original_slots.store.slot_path(1), "user://saves/slot_1.json")


func test_new_game_opens_the_team_select_with_the_starters() -> void:
	GameSession.battle_setup = BattleSetup.new()
	assert_true(GameSession.new_game(2))
	assert_eq(GameSession.active_slot, 2)
	assert_eq(GameSession.save_data.collection.size(), 6)
	assert_eq(GameSession.save_data.team.size(), 2, "the player team of default.tres")
	assert_null(GameSession.battle_setup, "the previous selection belonged to another save")
	assert_eq(GameSession.slots.get_info(2).state, SlotInfo.State.OK)
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_new_game_refuses_a_slot_with_a_save() -> void:
	GameSession.new_game(1)
	_targets.clear()
	assert_false(GameSession.new_game(1))
	assert_eq(_targets, [])


func test_continue_loads_the_slot() -> void:
	GameSession.new_game(3)
	GameSession.active_slot = 0
	GameSession.save_data = null
	_targets.clear()
	assert_true(GameSession.continue_game(3))
	assert_eq(GameSession.active_slot, 3)
	assert_eq(GameSession.save_data.collection.size(), 6)
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_continue_refuses_an_empty_slot() -> void:
	assert_false(GameSession.continue_game(1))
	assert_eq(GameSession.active_slot, 0)
	assert_eq(_targets, [])


func test_save_writes_the_active_slot() -> void:
	GameSession.new_game(1)
	GameSession.save_data.collection.find(1).nickname = "Ember"
	assert_true(GameSession.save())
	assert_eq(GameSession.slots.load_save(1).collection.find(1).nickname, "Ember")


func test_save_without_an_active_slot_does_nothing() -> void:
	assert_false(GameSession.save())


func test_deleting_the_active_slot_closes_it() -> void:
	GameSession.new_game(1)
	assert_eq(GameSession.delete_slot(1), OK)
	assert_eq(GameSession.active_slot, 0)
	assert_null(GameSession.save_data)
	assert_eq(GameSession.slots.get_info(1).state, SlotInfo.State.EMPTY)


func test_go_to_save_select() -> void:
	GameSession.replay_setup = BattleSetup.new()
	GameSession.go_to_save_select()
	assert_null(GameSession.replay_setup)
	assert_eq(_targets, [GameSession.SAVE_SELECT_SCENE])
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_game_session_saves`
Expected: FAIL (`slots` is not a member of the GameSession autoload).

- [ ] **Step 3: Extend `GameSession`**

Replace `battle/session/game_session.gd` with:

```gdscript
extends Node
## Autoload "GameSession" (Cycle 2 spec §3.3, Individual beasts spec §7.3): what the player picked
## for the next battle, and the save slot being played. Lives as long as the game runs.

## The battle scene (BattleScene).
const BATTLE_SCENE := "res://battle/battle_scene.tscn"
## Where "Team select (Esc)" leads.
const TEAM_SELECT_SCENE := "res://ui/team_select/team_select_screen.tscn"
## The save select screen, the main scene.
const SAVE_SELECT_SCENE := "res://ui/save_select/save_select_screen.tscn"
## Its player team sets the team size of a new game.
const DEFAULT_SETUP := "res://data/battles/default.tres"
const XP_CONFIG_PATH := "res://data/xp_config.tres"

## The battle the team select screen set up; null until the player picked one.
var battle_setup: BattleSetup
## The battle to fight again on restart: the last battle with its random members already
## drawn (BattleSetup.resolved). The battle scene takes it before anything else.
var replay_setup: BattleSetup
## Test seam: when valid, called with the scene path instead of changing the scene.
var scene_changer: Callable
## The save slots in user://saves. Tests replace it with slots on a temp directory.
var slots: SaveSlots
## The slot being played (1..SaveStore.SLOT_COUNT); 0 = none, e.g. a scene started from the editor.
var active_slot := 0
## The loaded save of [member active_slot]; null when there is none.
var save_data: SaveData


func _ready() -> void:
	slots = SaveSlots.new(
		SaveStore.new(),
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XP_CONFIG_PATH) as XpConfig
	)


## Leaves the current scene for the team select screen.
func go_to_team_select() -> void:
	replay_setup = null
	_change_scene(TEAM_SELECT_SCENE)


## Leaves the current scene for the save select screen.
func go_to_save_select() -> void:
	replay_setup = null
	_change_scene(SAVE_SELECT_SCENE)


## Starts a new battle of [param setup] (random members are drawn anew).
func start_battle(setup: BattleSetup) -> void:
	battle_setup = setup
	replay_setup = null
	_change_scene(BATTLE_SCENE)


## Fights [param resolved] again: the same beasts, random ones included.
func replay(resolved: BattleSetup) -> void:
	replay_setup = resolved
	_change_scene(BATTLE_SCENE)


## The replay setup, once: later calls return null until the next [method replay].
func take_replay_setup() -> BattleSetup:
	var setup := replay_setup
	replay_setup = null
	return setup


## Starts a new game in the empty slot [param slot] and opens the team select. False when the slot
## holds a file or writing failed.
func new_game(slot: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var save := slots.create(slot, _team_size(), _now(), rng)
	if save == null:
		return false
	_open(slot, save)
	return true


## Loads slot [param slot] and opens the team select. False when it is empty or corrupt.
func continue_game(slot: int) -> bool:
	var save := slots.load_save(slot)
	if save == null:
		return false
	_open(slot, save)
	return true


## Deletes slot [param slot]; closes it first when it is the active one.
func delete_slot(slot: int) -> Error:
	if slot == active_slot:
		active_slot = 0
		save_data = null
	return slots.delete(slot)


## Writes the active save with played_at = now. False without an active save or when writing
## failed.
func save() -> bool:
	if save_data == null or active_slot == 0:
		return false
	var error := slots.write(active_slot, save_data, _now())
	if error != OK:
		push_warning("GameSession: saving slot %d failed (%s)" % [active_slot, error_string(error)])
	return error == OK


func _open(slot: int, save: SaveData) -> void:
	active_slot = slot
	save_data = save
	battle_setup = null
	go_to_team_select()


func _team_size() -> int:
	var setup := load(DEFAULT_SETUP) as BattleSetup
	return setup.teams[maxi(setup.get_player_team(), 0)].members.size()


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _change_scene(path: String) -> void:
	if scene_changer.is_valid():
		scene_changer.call(path)
	else:
		get_tree().change_scene_to_file(path)
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_game_session_saves` → PASS (9 tests).
Run: `./scripts/test.ps1 -gselect=test_game_session` → PASS (the existing tests).

- [ ] **Step 5: Lint and commit**

Run: `./scripts/lint.ps1 -Fix`, then `./scripts/lint.ps1` → no problems.

```bash
git add battle/session/game_session.gd tests/battle/test_game_session_saves.gd tests/battle/test_game_session_saves.gd.uid
git commit -m "feat: GameSession plays a save slot

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Save select screen

**Files:**
- Create: `ui/save_select/save_slot_card.gd`, `ui/save_select/save_select_screen.gd`,
  `ui/save_select/save_select_screen.tscn`
- Test: `tests/ui/test_save_select_screen.gd`

- [ ] **Step 1: Write the failing test**

`tests/ui/test_save_select_screen.gd`:

```gdscript
extends GutTest
## Tests for the save select screen and its slot cards (Individual beasts spec §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCREEN := preload("res://ui/save_select/save_select_screen.tscn")

var _dir := ""
var _original_slots: SaveSlots
var _targets := []
var _screen: SaveSelectScreen


func before_each() -> void:
	_dir = Fx.temp_dir("save_select")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_species(), StatConfig.new(), XpConfig.new()
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	_targets = []
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _open() -> void:
	_screen = SCREEN.instantiate()
	add_child_autofree(_screen)
	await wait_process_frames(1)


func _write_corrupt(slot: int) -> void:
	var file := FileAccess.open(GameSession.slots.store.slot_path(slot), FileAccess.WRITE)
	file.store_string("{broken")
	file.close()


func test_three_empty_slots_offer_a_new_game() -> void:
	await _open()
	for slot in range(1, 4):
		var card := _screen.get_slot_card(slot)
		assert_true(card.get_new_game_button().visible)
		assert_false(card.get_continue_button().visible)
		assert_false(card.get_delete_button().visible)
		assert_eq(card.get_summary_text(), "Empty")


func test_new_game_creates_the_save_and_opens_the_team_select() -> void:
	await _open()
	_screen.get_slot_card(2).get_new_game_button().pressed.emit()
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])
	assert_eq(GameSession.active_slot, 2)
	assert_eq(GameSession.slots.get_info(2).state, SlotInfo.State.OK)


func test_a_slot_with_a_save_offers_continue_and_delete() -> void:
	GameSession.new_game(1)
	_targets.clear()
	await _open()
	var card := _screen.get_slot_card(1)
	assert_false(card.get_new_game_button().visible)
	assert_true(card.get_continue_button().visible)
	assert_true(card.get_delete_button().visible)
	assert_string_contains(card.get_summary_text(), "6 beasts")
	assert_string_contains(card.get_summary_text(), "highest level 5")
	card.get_continue_button().pressed.emit()
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])
	assert_eq(GameSession.active_slot, 1)


func test_delete_asks_first() -> void:
	GameSession.new_game(3)
	await _open()
	_screen.get_slot_card(3).get_delete_button().pressed.emit()
	assert_eq(GameSession.slots.get_info(3).state, SlotInfo.State.OK, "not deleted yet")
	assert_string_contains(_screen.get_confirm_dialog().dialog_text, "slot 3")
	_screen.get_confirm_dialog().confirmed.emit()
	assert_eq(GameSession.slots.get_info(3).state, SlotInfo.State.EMPTY)
	assert_true(_screen.get_slot_card(3).get_new_game_button().visible, "the card is refreshed")


func test_a_corrupt_slot_offers_only_delete() -> void:
	_write_corrupt(2)
	await _open()
	var card := _screen.get_slot_card(2)
	assert_false(card.get_new_game_button().visible)
	assert_false(card.get_continue_button().visible)
	assert_true(card.get_delete_button().visible)
	assert_string_contains(card.get_summary_text(), "cannot be read")


func test_format_time_gives_date_and_minutes() -> void:
	var text := SaveSlotCard.format_time(1766234567)
	assert_eq(text.length(), 16)
	assert_eq(text[4], "-")
	assert_eq(text[10], " ")
```

- [ ] **Step 2: Run it to verify it fails**

Run: `./scripts/test.ps1 -gselect=test_save_select_screen`
Expected: FAIL (the scene file does not exist / `SaveSelectScreen` is not declared).

- [ ] **Step 3: Write `SaveSlotCard`**

`ui/save_select/save_slot_card.gd`:

```gdscript
class_name SaveSlotCard
extends PanelContainer
## One slot on the save select screen (Individual beasts spec §8.2): its summary and the buttons that
## fit its state: New game when empty, Continue and Delete when it holds a save, only Delete when the
## save cannot be read.

signal new_game_pressed
signal continue_pressed
signal delete_pressed

const MIN_SIZE := Vector2(260, 180)

var _title := Label.new()
var _summary := Label.new()
var _new_game := Button.new()
var _continue := Button.new()
var _delete := Button.new()


func _init() -> void:
	custom_minimum_size = MIN_SIZE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	_title.add_theme_font_size_override("font_size", 22)
	box.add_child(_title)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_summary)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	_new_game.text = "New game"
	_new_game.pressed.connect(new_game_pressed.emit)
	buttons.add_child(_new_game)
	_continue.text = "Continue"
	_continue.pressed.connect(continue_pressed.emit)
	buttons.add_child(_continue)
	_delete.text = "Delete"
	_delete.pressed.connect(delete_pressed.emit)
	buttons.add_child(_delete)


func show_info(info: SlotInfo) -> void:
	_title.text = "Slot %d" % info.slot
	_new_game.visible = info.state == SlotInfo.State.EMPTY
	_continue.visible = info.state == SlotInfo.State.OK
	_delete.visible = info.state != SlotInfo.State.EMPTY
	match info.state:
		SlotInfo.State.EMPTY:
			_summary.text = "Empty"
		SlotInfo.State.OK:
			_summary.text = (
				"%d beasts · highest level %d\nLast played %s"
				% [info.beast_count, info.highest_level, format_time(info.played_at)]
			)
		_:
			_summary.text = "This save cannot be read. Delete it to use the slot again."


func get_summary_text() -> String:
	return _summary.text


func get_new_game_button() -> Button:
	return _new_game


func get_continue_button() -> Button:
	return _continue


func get_delete_button() -> Button:
	return _delete


## [param unix] (seconds) as local "YYYY-MM-DD HH:MM".
static func format_time(unix: int) -> String:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	return Time.get_datetime_string_from_unix_time(unix + bias * 60, true).left(16)
```

- [ ] **Step 4: Write `SaveSelectScreen`**

`ui/save_select/save_select_screen.gd`:

```gdscript
class_name SaveSelectScreen
extends Control
## The save select screen, the main scene (Individual beasts spec §8.2): one card per save slot.
## New game and Continue open the team select through GameSession; Delete asks first.

## Node path of the GameSession autoload (see BattleScene.SESSION_PATH).
const SESSION_PATH := "/root/GameSession"
const BACKGROUND := Color(0.1, 0.11, 0.14)

var _cards: Array[SaveSlotCard] = []
var _confirm := ConfirmationDialog.new()
var _pending_delete := 0


func _ready() -> void:
	_build()
	refresh()


## Shows the current state of every slot.
func refresh() -> void:
	var slots: SaveSlots = _session().slots
	for index in _cards.size():
		_cards[index].show_info(slots.get_info(index + 1))


## The card of slot [param slot] (1..SaveStore.SLOT_COUNT).
func get_slot_card(slot: int) -> SaveSlotCard:
	return _cards[slot - 1]


func get_confirm_dialog() -> ConfirmationDialog:
	return _confirm


func _session() -> Node:
	return get_node(SESSION_PATH)


func _build() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 24)
	center.add_child(page)
	var title := Label.new()
	title.text = "BeastTamer"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	page.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	page.add_child(row)
	for slot in range(1, SaveStore.SLOT_COUNT + 1):
		var card := SaveSlotCard.new()
		card.new_game_pressed.connect(_on_new_game.bind(slot))
		card.continue_pressed.connect(_on_continue.bind(slot))
		card.delete_pressed.connect(_on_delete.bind(slot))
		row.add_child(card)
		_cards.append(card)
	_confirm.title = "Delete save"
	_confirm.confirmed.connect(_on_delete_confirmed)
	add_child(_confirm)


func _on_new_game(slot: int) -> void:
	if not _session().new_game(slot):
		refresh()


func _on_continue(slot: int) -> void:
	if not _session().continue_game(slot):
		refresh()


func _on_delete(slot: int) -> void:
	_pending_delete = slot
	_confirm.dialog_text = "Delete the save in slot %d? This cannot be undone." % slot
	_confirm.popup_centered()


func _on_delete_confirmed() -> void:
	if _pending_delete > 0:
		_session().delete_slot(_pending_delete)
		_pending_delete = 0
	refresh()
```

- [ ] **Step 5: Create the scene**

`ui/save_select/save_select_screen.tscn` (same layout as the team select scene file):

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://ui/save_select/save_select_screen.gd" id="1_screen"]

[node name="SaveSelectScreen" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
script = ExtResource("1_screen")
```

- [ ] **Step 6: Run it to verify it passes**

Run: `./scripts/test.ps1 -gselect=test_save_select_screen` → PASS (6 tests). If
`popup_centered` misbehaves headless, report it; the tests only need `dialog_text` and the
`confirmed` signal.

- [ ] **Step 7: Lint and commit**

Run: `./scripts/lint.ps1 -Fix`, then `./scripts/lint.ps1` → no problems.

```bash
git add ui/save_select tests/ui/test_save_select_screen.gd tests/ui/test_save_select_screen.gd.uid
git commit -m "feat: add the save select screen

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: Main scene and "Change save"

**Files:**
- Modify: `project.godot` (`run/main_scene`)
- Modify: `ui/team_select/team_select_screen.gd` (button, getter, handler)
- Test: `tests/ui/test_team_select_flow.gd`

- [ ] **Step 1: Change the tests**

In `tests/ui/test_team_select_flow.gd`, replace `test_the_team_select_screen_is_the_main_scene` with:

```gdscript
func test_the_save_select_screen_is_the_main_scene() -> void:
	assert_eq(GameSession.TEAM_SELECT_SCENE, "res://ui/team_select/team_select_screen.tscn")
	assert_eq(GameSession.SAVE_SELECT_SCENE, "res://ui/save_select/save_select_screen.tscn")
	assert_eq(
		ProjectSettings.get_setting("application/run/main_scene"), GameSession.SAVE_SELECT_SCENE
	)


func test_change_save_opens_the_save_select() -> void:
	var screen: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.get_change_save_button().pressed.emit()
	assert_eq(_targets, [GameSession.SAVE_SELECT_SCENE])
```

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_team_select_flow`
Expected: FAIL (`get_change_save_button` not found; the main scene is still the team select).

- [ ] **Step 3: Switch the main scene**

In `project.godot`, set:

```
run/main_scene="res://ui/save_select/save_select_screen.tscn"
```

(If Godot stored a `uid://` value there, replace it with this path; keep the rest of the file.)

- [ ] **Step 4: Add the button to the team select**

In `ui/team_select/team_select_screen.gd`:
- add the member `var _change_save: Button` after `var _fight: Button`;
- add the getter after `get_fight_button()`:

```gdscript
func get_change_save_button() -> Button:
	return _change_save
```

- in `_build_bottom`, insert at the start of the `fight_box` block, right after
  `fight_box.alignment = BoxContainer.ALIGNMENT_END`:

```gdscript
	_change_save = Button.new()
	_change_save.text = "Change save"
	# Without focus: Enter (FIGHT) must not press it.
	_change_save.focus_mode = Control.FOCUS_NONE
	_change_save.pressed.connect(_on_change_save)
	fight_box.add_child(_change_save)
```

- add the handler after `_on_fight`:

```gdscript
func _on_change_save() -> void:
	var session := get_node_or_null(SESSION_PATH)
	if session != null:
		session.go_to_save_select()
```

- [ ] **Step 5: Run them to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_team_select_flow` → PASS.
Run: `./scripts/test.ps1 -gselect=test_team_select_screen` → PASS (layout unchanged otherwise).

- [ ] **Step 6: Lint and commit**

Run: `./scripts/lint.ps1` → no problems.

```bash
git add project.godot ui/team_select/team_select_screen.gd tests/ui/test_team_select_flow.gd
git commit -m "feat: open the game on the save select, change save from the team select

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Spec, roadmap and full check

**Files:**
- Modify: `docs/superpowers/specs/2026-12-20-individual-beasts-design.md`, `ROADMAP.md`

- [ ] **Step 1: Update the spec**

- §6.3: add after the `SaveSerializer` bullet: "`GenomeSerializer` and `BeastSerializer` handle the
  parts; the JSON layout is in `docs/superpowers/plans/2026-12-20-save-system.md`. Ability ids are
  resolved through the beast's species pool. `SaveStore` writes with full float precision and treats a
  left-over temp file without its slot file as the save (a rename may remove the target before
  moving)."
- §6.4: in the row "Unknown ability id", replace the text with "The ability is dropped from the
  loadout, as are duplicates and entries beyond four; an empty loadout means the default loadout".
- §8.3: in the bullet "New buttons: "Collection" and "Change save"", add "("Change save" came with
  item 4)".

- [ ] **Step 2: Tick the roadmap item**

In `ROADMAP.md`, Cycle 3.2, change `* [ ] Save system — ...` to `* [x] Save system — ...`.

- [ ] **Step 3: Run everything**

Run: `./scripts/test.ps1` → all pass: 884 + 8 + 16 + 9 + 5 + 11 + 7 + 9 + 6 + 1 = 956 (the main
scene test is renamed, the Change save test is new).
Run: `./scripts/lint.ps1` → no problems.

- [ ] **Step 4: Check the game by hand**

Run: `./scripts/editor.ps1`, press F5. Expected: the save select opens with three empty slots;
New game in slot 1 opens the team select; "Change save" returns to the save select, which now shows
slot 1 with 6 beasts at level 5; Continue opens the team select; Delete asks and empties the slot.
Report what you saw (or that you could not run the editor).

- [ ] **Step 5: Commit**

```bash
git add ROADMAP.md docs/superpowers/specs/2026-12-20-individual-beasts-design.md
git commit -m "docs: tick save system, serializer notes in the spec

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 6: Stop and hand over**

Summarize the branch for the user and ask them to review it (including a quick look at the save select
screen). Do not merge: merging into `development` needs the user's explicit approval.
