# Inheritance Implementation Plan (Cycle 3.3, item 1)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Beasts have a sex, ancestors, size and colour genes and hidden broken alleles; the rules decide
who can breed and build a child genome from two parents; old saves load without losing anything.

**Architecture:** Pure logic only. `core/genetics/` gets `GeneticsConfig`, `Sex` and `Inheritance`, and the
existing classes learn the two new groups and the expression of defective genes. A new package
`core/breeding/` holds `BreedingRules` and `Kinship`. The save format becomes schema version 2; a separate
`SaveMigration` turns version 1 data into version 2 data before the normal serializers read it.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-22-breeding-design.md` §3, §4, §8, §9.2 (sex, allele view), §10
item 1, §11.

---

## Conventions for every task

- Branch: `feature/inheritance`, created from `development` in Task 0.
- Tests from the project root in PowerShell:
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first and creates `.gd.uid` files next to new scripts;
    commit them). The full suite takes more than 2 minutes: use a long timeout.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, at most 20 public methods per
  file (test functions and `before_each` count), at most 6 returns per function, member order (signals,
  enums, consts, static vars, exports, public vars, private vars, onready vars, functions).
- TDD: run every new test and watch it fail before you write the production code.
- LF line endings, tabs, valid UTF-8. Commit messages end with
  `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. No push, no merge.
- Do not call `push_error` or `push_warning` in code paths that tests exercise on purpose.
- Stage files by name. `assets/models/quaternius_ultimate_monsters/Tribal_Atlas_Monsters.png.import` has an
  unrelated local change by the Godot editor: never commit it here.

## Design decisions (made while planning)

- **`GeneticsConfig` starts with two fields**, `mutation_chance` and `wild_broken_chance`. The other fields
  of spec §4.5 come with the branches that read them.
- **`genetics` is an optional last parameter** of `BeastInstance.create`, `BattleSetup.resolved`,
  `StarterCollection.create_save` and `SaveSlots.new`. `null` means the script defaults of
  `GeneticsConfig`, not "no defects", so a forgotten argument cannot switch defects off. All production
  callers pass the live file.
- **`Genome.random`, `Gene.random` and `Allele.random` default to a broken chance of 0.** Only
  `BeastInstance.create` passes `wild_broken_chance`.
- **Unknown gene groups are not inherited.** A child has exactly the groups of `GeneGroups.layout()`.
- **`Kinship.set_parents` fills the ancestry of a child.** Order of `grandparent_ids`: mother's mother,
  mother's father, father's mother, father's father.
- **`SaveMigration` works on raw data** and only for beasts of a known species. A beast of an unknown
  species stays raw and unchanged; if its species returns, the serializer repairs it with a warning.
- **`SaveData.migrated`** (not saved) tells `GameSession` to write the save once after opening it.
  `SaveSlots.get_info` never writes.
- **New test files** instead of longer ones: `test_game_data.gd` and `test_beast_serializer.gd` already have
  20 public methods.
- **No downgrade:** the version on `development` shows a version 2 save as corrupt. Copy the save folder
  before the manual check (Task 11).

## File map

| File | Change |
|---|---|
| `core/genetics/genetics_config.gd`, `data/genetics_config.tres` | **new**: `GeneticsConfig` |
| `core/genetics/sex.gd` | **new**: `Sex` |
| `core/genetics/inheritance.gd` | **new**: `Inheritance` |
| `core/genetics/gene_groups.gd` | size and colour groups |
| `core/genetics/allele.gd`, `gene.gd`, `genome.gd` | broken chance, expression, group values |
| `core/breeding/breeding_rules.gd` | **new**: `BreedingRules` |
| `core/breeding/kinship.gd` | **new**: `Kinship` |
| `core/types/creature_type_data.gd`, `data/creature_types/*.tres` | breeding group |
| `core/combat/beast_species_data.gd`, `data/species/{felsbrecher,funkenwerk}.tres` | `genderless` |
| `core/combat/data_validator.gd` | `validate_genetics_config`, breeding group check |
| `core/collection/beast_instance.gd` | sex, ancestry, defects of new beasts |
| `core/collection/genome_serializer.gd`, `beast_serializer.gd`, `save_serializer.gd`, `save_data.gd` | schema version 2 |
| `core/collection/save_migration.gd` | **new**: `SaveMigration` |
| `core/collection/starter_collection.gd`, `core/battle/battle_setup.gd`, `battle/battle_scene.gd`, `battle/session/save_slots.gd`, `battle/session/game_session.gd`, `ui/collection/collection_screen.gd`, `tools/balance_sim.gd` | pass `GeneticsConfig`; rewrite a migrated save |
| `ui/collection/beast_detail_panel.gd`, `debug_panel.gd` | sex; size and colour genes |

---

### Task 0: Branch

- [ ] **Step 1: Create the branch**

```powershell
git checkout development
git checkout -b feature/inheritance
```

- [ ] **Step 2: Run the full suite as a baseline**

Run: `./scripts/test.ps1` — Expected: all tests pass. Note the number of tests.

---

### Task 1: `GeneticsConfig`

**Files:**
- Create: `core/genetics/genetics_config.gd`, `data/genetics_config.tres`
- Modify: `core/combat/data_validator.gd` (after `validate_xp_config`)
- Test: `tests/unit/genetics/test_genetics_config.gd`

- [ ] **Step 1: Write the failing test**

```gdscript
extends GutTest
## Tests for GeneticsConfig and its validation (Breeding spec §4.5).


func test_start_values() -> void:
	var config := GeneticsConfig.new()
	assert_almost_eq(config.mutation_chance, 0.01, 0.000001)
	assert_almost_eq(config.wild_broken_chance, 0.05, 0.000001)


func test_the_live_file_is_valid() -> void:
	var config := load(GeneticsConfig.PATH) as GeneticsConfig
	assert_not_null(config)
	assert_eq(DataValidator.validate_genetics_config(config), [] as Array[String])


func test_chances_must_be_between_0_and_1() -> void:
	var config := GeneticsConfig.new()
	config.mutation_chance = -0.1
	config.wild_broken_chance = 1.5
	var errors := DataValidator.validate_genetics_config(config)
	assert_eq(errors.size(), 2)
	assert_string_contains(errors[0], "mutation_chance")
	assert_string_contains(errors[1], "wild_broken_chance")
```

- [ ] **Step 2: Run it**

Run: `./scripts/test.ps1 -gselect=test_genetics_config` — Expected: FAIL (parse error, `GeneticsConfig`
not declared).

- [ ] **Step 3: Implement**

`core/genetics/genetics_config.gd`:

```gdscript
class_name GeneticsConfig
extends Resource
## Tunable genetics values (Breeding spec §4.5). Live values: data/genetics_config.tres.

## The live values.
const PATH := "res://data/genetics_config.tres"

@export_group("Defects")
## Chance that an inherited allele breaks (spec §4.3).
@export_range(0.0, 1.0, 0.001) var mutation_chance: float = 0.01
## Chance that an allele of a newly generated beast is broken (spec §4.4).
@export_range(0.0, 1.0, 0.001) var wild_broken_chance: float = 0.05
```

`data/genetics_config.tres`:

```
[gd_resource type="Resource" script_class="GeneticsConfig" format=3]

[ext_resource type="Script" path="res://core/genetics/genetics_config.gd" id="1_genetics"]

[resource]
script = ExtResource("1_genetics")
```

`core/combat/data_validator.gd`, after `validate_xp_config`:

```gdscript
static func validate_genetics_config(config: GeneticsConfig) -> Array[String]:
	var errors: Array[String] = []
	for field in ["mutation_chance", "wild_broken_chance"]:
		var chance := float(config.get(field))
		if chance < 0.0 or chance > 1.0:
			errors.append("GeneticsConfig: %s must be between 0 and 1" % field)
	return errors
```

- [ ] **Step 4: Run the test** — Expected: 3 tests pass.

- [ ] **Step 5: Commit**

```bash
git add core/genetics/genetics_config.gd core/genetics/genetics_config.gd.uid data/genetics_config.tres core/combat/data_validator.gd tests/unit/genetics/test_genetics_config.gd tests/unit/genetics/test_genetics_config.gd.uid
git commit -m "feat: add GeneticsConfig"
```

---

### Task 2: Size and colour groups, expression

**Files:**
- Modify: `core/genetics/gene_groups.gd`, `core/genetics/gene.gd`, `core/genetics/genome.gd`
- Modify: `tests/unit/genetics/test_gene_groups.gd` (`test_layout_has_four_genes_per_stat_group`)
- Test: `tests/unit/genetics/test_expression.gd`

- [ ] **Step 1: Write the failing tests**

`tests/unit/genetics/test_expression.gd`:

```gdscript
extends GutTest
## Tests for the expression of genes (Breeding spec §4.1, §4.2): defective genes count 0, and the
## size and colour groups have a value like an IV.


func _gene(active: float, active_broken: bool, recessive_broken: bool) -> Gene:
	return Gene.new(Allele.new(active, active_broken), Allele.new(7.0, recessive_broken))


func test_an_intact_gene_expresses_its_active_allele() -> void:
	var gene := _gene(3.0, false, false)
	assert_false(gene.is_defective())
	assert_almost_eq(gene.get_expressed_value(), 3.0, 0.0001)


func test_one_broken_allele_changes_nothing() -> void:
	var gene := _gene(3.0, false, true)
	assert_false(gene.is_defective())
	assert_almost_eq(gene.get_expressed_value(), 3.0, 0.0001)


func test_a_gene_with_two_broken_alleles_counts_0() -> void:
	var gene := _gene(3.0, true, true)
	assert_true(gene.is_defective())
	assert_eq(gene.get_expressed_value(), 0.0)


func test_a_defective_gene_lowers_the_iv() -> void:
	var id := GeneGroups.stat_group(Stat.Type.SPEED)
	var genome := Genome.new()
	var genes: Array[Gene] = [
		_gene(3.0, true, true),
		_gene(3.0, false, false),
		_gene(3.0, false, true),
		_gene(3.0, false, false),
	]
	genome.set_group(id, genes)
	assert_eq(genome.get_iv(Stat.Type.SPEED), 9)
	assert_eq(genome.count_defective(id), 1)


func test_every_group_has_a_value() -> void:
	var genome := Genome.new()
	var genes: Array[Gene] = []
	for i in GeneGroups.APPEARANCE_GENES:
		genes.append(_gene(8.0, false, false))
	genome.set_group(GeneGroups.COLOUR, genes)
	assert_eq(genome.get_value(GeneGroups.COLOUR), 31)
	assert_eq(genome.get_value(GeneGroups.SIZE), 0, "a missing group")
	assert_eq(genome.count_defective(GeneGroups.SIZE), 0, "a missing group")


func test_appearance_group_ids_are_fixed() -> void:
	assert_eq(
		GeneGroups.appearance_groups(),
		[&"size", &"colour"] as Array[StringName],
		"persisted in save files: never change an id"
	)
```

In `tests/unit/genetics/test_gene_groups.gd` replace `test_layout_has_four_genes_per_stat_group` with:

```gdscript
func test_layout_has_four_genes_per_group() -> void:
	var layout := GeneGroups.layout()
	assert_eq(layout.size(), Stat.Type.size() + 2, "nine stats, size and colour")
	for stat in Stat.all():
		assert_eq(layout[GeneGroups.stat_group(stat)], 4)
	assert_eq(layout[GeneGroups.SIZE], 4)
	assert_eq(layout[GeneGroups.COLOUR], 4)
	assert_eq(GeneGroups.STAT_GENES, 4)
```

- [ ] **Step 2: Run them**

Run: `./scripts/test.ps1 -gselect=test_expression` and `./scripts/test.ps1 -gselect=test_gene_groups` —
Expected: FAIL (`GeneGroups.COLOUR`, `is_defective` not found).

- [ ] **Step 3: Implement**

`core/genetics/gene_groups.gd`: replace the class comment, add the constants after `STAT_GENES`, and
replace `layout()`:

```gdscript
class_name GeneGroups
extends RefCounted
## The gene groups of a full genome and their gene counts: one group per stat (Individual beasts
## spec §3.1) and the appearance groups size and colour (Breeding spec §4.1).

## Genes per stat group; their expressed values sum to the stat's IV.
const STAT_GENES := 4
## Genes per appearance group.
const APPEARANCE_GENES := 4
## Persisted in save files: never change an id.
const SIZE := &"size"
const COLOUR := &"colour"
```

```gdscript
## The groups that only change the look of a beast.
static func appearance_groups() -> Array[StringName]:
	return [SIZE, COLOUR] as Array[StringName]


## Every group of a full genome: group id (StringName) -> gene count (int).
static func layout() -> Dictionary:
	var groups := {}
	for stat in Stat.all():
		groups[stat_group(stat)] = STAT_GENES
	for id in appearance_groups():
		groups[id] = APPEARANCE_GENES
	return groups
```

`core/genetics/gene.gd`, at the end:

```gdscript
## Whether both alleles are broken (Breeding spec §4.2).
func is_defective() -> bool:
	return active.broken and recessive.broken


## What the gene adds to the value of its group: the active allele's value, 0 when defective.
func get_expressed_value() -> float:
	return 0.0 if is_defective() else active.value
```

`core/genetics/genome.gd`: replace `get_iv` with these three methods, and in the class comment replace the
last sentence with "The IV of a stat is the value of its stat group."

```gdscript
## The value of group [param id]: the floored sum of its genes' expressed values, 0–31; 0 when the
## group is missing.
func get_value(id: StringName) -> int:
	var total := 0.0
	for gene in get_group(id):
		total += gene.get_expressed_value()
	return clampi(floori(total), 0, StatFormula.MAX_IV)


## How many genes of group [param id] are defective (Breeding spec §4.2).
func count_defective(id: StringName) -> int:
	var count := 0
	for gene in get_group(id):
		if gene.is_defective():
			count += 1
	return count


## The IV of [param stat] (a Stat.Type), 0–31.
func get_iv(stat: int) -> int:
	return get_value(GeneGroups.stat_group(stat))
```

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_expression`, `-gselect=test_gene` and `-gselect=test_genome` —
Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add core/genetics tests/unit/genetics
git commit -m "feat: size and colour genes, defective genes count 0"
```

---

### Task 3: Broken alleles in random genomes

**Files:**
- Modify: `core/genetics/allele.gd`, `core/genetics/gene.gd`, `core/genetics/genome.gd`
- Test: `tests/unit/genetics/test_random_defects.gd`

- [ ] **Step 1: Write the failing test**

```gdscript
extends GutTest
## Tests for broken alleles in random genomes (Breeding spec §4.4).


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


## [broken alleles, all alleles, genes with a broken active and an intact recessive allele]
func _count(genome: Genome) -> Array[int]:
	var broken := 0
	var total := 0
	var wrong_order := 0
	for id in genome.get_group_ids():
		for gene in genome.get_group(id):
			total += 2
			broken += int(gene.active.broken) + int(gene.recessive.broken)
			wrong_order += int(gene.active.broken and not gene.recessive.broken)
	return [broken, total, wrong_order]


func test_random_genomes_are_intact_by_default() -> void:
	assert_eq(_count(Genome.random(_rng(1)))[0], 0)


func test_a_chance_of_1_breaks_every_allele() -> void:
	var counts := _count(Genome.random(_rng(1), {}, 1.0))
	assert_eq(counts[0], counts[1])


func test_the_chance_sets_the_share_of_broken_alleles() -> void:
	var rng := _rng(77)
	var broken := 0
	var total := 0
	var wrong_order := 0
	for i in 100:
		var counts := _count(Genome.random(rng, {}, 0.05))
		broken += counts[0]
		total += counts[1]
		wrong_order += counts[2]
	assert_between(float(broken) / total, 0.04, 0.06, "share of broken alleles")
	assert_eq(wrong_order, 0, "a single broken allele is recessive")
```

- [ ] **Step 2: Run it**

Run: `./scripts/test.ps1 -gselect=test_random_defects` — Expected: FAIL (too many arguments for
`Genome.random`).

- [ ] **Step 3: Implement**

`core/genetics/allele.gd`: replace the class comment and `random`:

```gdscript
class_name Allele
extends RefCounted
## One allele of a gene (Individual beasts spec §3.1): a value 0 <= value < MAX_VALUE and whether
## it is broken (Breeding spec §4). Alleles and genes are shared by reference (e.g. a Genome's
## genes): code that must not affect other owners (Inheritance) copies them instead of mutating.
```

```gdscript
## An allele with a uniformly random value (spec §3.3), broken with [param broken_chance].
static func random(rng: RandomNumberGenerator, broken_chance: float = 0.0) -> Allele:
	var allele := from_unit(rng.randf())
	allele.broken = broken_chance > 0.0 and rng.randf() < broken_chance
	return allele
```

`core/genetics/gene.gd`, replace `random`:

```gdscript
## A gene of two random alleles (spec §3.3), each broken with [param broken_chance].
static func random(rng: RandomNumberGenerator, broken_chance: float = 0.0) -> Gene:
	return Gene.new(Allele.random(rng, broken_chance), Allele.random(rng, broken_chance))
```

`core/genetics/genome.gd`, replace `random` and add `random_genes` after it:

```gdscript
## A genome whose groups of [param layout] (group id -> gene count; empty =
## GeneGroups.layout()) are filled with random genes (spec §3.3); each allele is broken with
## [param broken_chance] (Breeding spec §4.4).
static func random(
	rng: RandomNumberGenerator, layout: Dictionary = {}, broken_chance: float = 0.0
) -> Genome:
	var groups := layout if not layout.is_empty() else GeneGroups.layout()
	var genome := Genome.new()
	for id: StringName in groups:
		genome.set_group(id, random_genes(rng, int(groups[id]), broken_chance))
	return genome


## [param count] random genes for one group.
static func random_genes(
	rng: RandomNumberGenerator, count: int, broken_chance: float = 0.0
) -> Array[Gene]:
	var genes: Array[Gene] = []
	for i in count:
		genes.append(Gene.random(rng, broken_chance))
	return genes
```

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_random_defects`, `-gselect=test_allele`, `-gselect=test_gene`,
`-gselect=test_genome` — Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add core/genetics tests/unit/genetics
git commit -m "feat: random genomes can carry broken alleles"
```

---

### Task 4: Sex and ancestry of a beast, defects in new beasts

**Files:**
- Create: `core/genetics/sex.gd`
- Modify: `core/combat/beast_species_data.gd`, `data/species/felsbrecher.tres`,
  `data/species/funkenwerk.tres`, `core/collection/beast_instance.gd`,
  `core/collection/starter_collection.gd`, `core/battle/battle_setup.gd`, `battle/battle_scene.gd`,
  `battle/session/save_slots.gd`, `battle/session/game_session.gd`, `ui/collection/collection_screen.gd`,
  `tools/balance_sim.gd`
- Test: `tests/unit/genetics/test_sex.gd`, `tests/unit/collection/test_beast_origin.gd`

- [ ] **Step 1: Write the failing tests**

`tests/unit/genetics/test_sex.gd`:

```gdscript
extends GutTest
## Tests for Sex (Breeding spec §3.2, §8.1).

const Fx = preload("res://tests/helpers/fixtures.gd")


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	return rng


func test_random_is_female_or_male_with_equal_chance() -> void:
	var rng := _rng()
	var species := Fx.species()
	var counts := {Sex.Type.FEMALE: 0, Sex.Type.MALE: 0, Sex.Type.NONE: 0}
	for i in 1000:
		counts[Sex.random(species, rng)] += 1
	assert_eq(counts[Sex.Type.NONE], 0)
	assert_between(counts[Sex.Type.FEMALE], 440, 560)


func test_a_genderless_species_has_no_sex() -> void:
	var species := Fx.species()
	species.genderless = true
	assert_eq(Sex.random(species, _rng()), Sex.Type.NONE)


func test_matches_the_species() -> void:
	var species := Fx.species()
	assert_true(Sex.matches(Sex.Type.FEMALE, species))
	assert_true(Sex.matches(Sex.Type.MALE, species))
	assert_false(Sex.matches(Sex.Type.NONE, species))
	assert_false(Sex.matches(Sex.UNKNOWN, species))
	species.genderless = true
	assert_true(Sex.matches(Sex.Type.NONE, species))
	assert_false(Sex.matches(Sex.Type.MALE, species))


func test_ids_round_trip() -> void:
	assert_eq(Sex.to_id(Sex.Type.FEMALE), "female")
	assert_eq(Sex.to_id(Sex.Type.MALE), "male")
	assert_eq(Sex.to_id(Sex.Type.NONE), "none")
	for sex: int in Sex.Type.values():
		assert_eq(Sex.from_id(Sex.to_id(sex)), sex)


func test_unknown_ids() -> void:
	assert_eq(Sex.from_id("other"), Sex.UNKNOWN)
	assert_eq(Sex.from_id(null), Sex.UNKNOWN)
	assert_eq(Sex.from_id([1]), Sex.UNKNOWN)


func test_display_names() -> void:
	assert_eq(Sex.display_name(Sex.Type.FEMALE), "Female")
	assert_eq(Sex.display_name(Sex.Type.MALE), "Male")
	assert_eq(Sex.display_name(Sex.Type.NONE), "Genderless")


func test_the_genderless_species_of_the_roster() -> void:
	var ids := []
	for species in Roster.load_species():
		if species.genderless:
			ids.append(species.id)
	assert_eq(ids, [&"felsbrecher", &"funkenwerk"])
```

`tests/unit/collection/test_beast_origin.gd`:

```gdscript
extends GutTest
## Tests for the sex, ancestry and hidden defects of newly generated beasts (Breeding spec §3.2,
## §3.4, §4.4) and for the config that reaches them.

const Fx = preload("res://tests/helpers/fixtures.gd")


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return rng


func _config(broken_chance: float) -> GeneticsConfig:
	var config := GeneticsConfig.new()
	config.wild_broken_chance = broken_chance
	return config


## Share of broken alleles in the genome of [param beast].
func _broken_share(beast: BeastInstance) -> float:
	var broken := 0
	var total := 0
	for id in beast.genome.get_group_ids():
		for gene in beast.genome.get_group(id):
			broken += int(gene.active.broken) + int(gene.recessive.broken)
			total += 2
	return float(broken) / total


func test_a_created_beast_has_a_sex_and_no_ancestors() -> void:
	var beast := BeastInstance.create(Fx.species(), 5, _rng(), StatConfig.new(), XpConfig.new())
	assert_true(Sex.matches(beast.sex, beast.species))
	assert_eq(beast.mother_id, 0)
	assert_eq(beast.father_id, 0)
	assert_eq(beast.grandparent_ids, [0, 0, 0, 0] as Array[int])


func test_create_uses_the_broken_chance_of_the_config() -> void:
	for chance: float in [0.0, 1.0]:
		var beast := BeastInstance.create(
			Fx.species(), 5, _rng(), StatConfig.new(), XpConfig.new(), _config(chance)
		)
		assert_eq(_broken_share(beast), chance)


func test_without_a_config_the_script_defaults_apply() -> void:
	var rng := _rng()
	var share := 0.0
	for i in 50:
		var beast := BeastInstance.create(Fx.species(), 5, rng, StatConfig.new(), XpConfig.new())
		share += _broken_share(beast) / 50.0
	assert_between(share, 0.035, 0.065)


func test_starters_use_the_config() -> void:
	var save := StarterCollection.create_save(
		[Fx.species()], 1, 0, _rng(), StatConfig.new(), XpConfig.new(), _config(1.0)
	)
	assert_eq(_broken_share(save.collection.find(1)), 1.0)


func test_enemy_instances_use_the_config() -> void:
	var setup := Fx.battle_setup([Fx.team_setup(1), Fx.team_setup(1)])
	setup.individual_beasts = true
	var resolved := setup.resolved(
		[], _rng(), StatConfig.new(), XpConfig.new(), _config(1.0)
	)
	assert_eq(_broken_share(resolved.teams[1].members[0].beast), 1.0)
```

- [ ] **Step 2: Run them**

Run: `./scripts/test.ps1 -gselect=test_sex` and `-gselect=test_beast_origin` — Expected: FAIL (`Sex` not
declared).

- [ ] **Step 3: Implement `Sex` and `genderless`**

`core/genetics/sex.gd`:

```gdscript
class_name Sex
extends RefCounted
## The sex of a beast (Breeding spec §3.2): female or male with equal chance, NONE exactly for
## genderless species.

enum Type { FEMALE, MALE, NONE }

## [method from_id] result for anything that is not a stored id.
const UNKNOWN := -1
## Persisted in save files: never change an id.
const _IDS := {Type.FEMALE: "female", Type.MALE: "male", Type.NONE: "none"}
const _NAMES := {Type.FEMALE: "Female", Type.MALE: "Male", Type.NONE: "Genderless"}


static func random(species: BeastSpeciesData, rng: RandomNumberGenerator) -> int:
	if species.genderless:
		return Type.NONE
	return Type.FEMALE if rng.randf() < 0.5 else Type.MALE


## Whether a beast of [param species] can have [param sex]; false for UNKNOWN.
static func matches(sex: int, species: BeastSpeciesData) -> bool:
	if species.genderless:
		return sex == Type.NONE
	return sex == Type.FEMALE or sex == Type.MALE


static func to_id(sex: int) -> String:
	return _IDS[sex]


## The sex stored as [param id], or [constant UNKNOWN].
static func from_id(id: Variant) -> int:
	if id is String:
		for sex: int in _IDS:
			if _IDS[sex] == id:
				return sex
	return UNKNOWN


static func display_name(sex: int) -> String:
	return _NAMES[sex]
```

`core/combat/beast_species_data.gd`, after `training_dummy`:

```gdscript
## Beasts of this species have no sex and take the missing role when breeding (Breeding spec §3.2).
@export var genderless := false
```

In `data/species/felsbrecher.tres` and `data/species/funkenwerk.tres` add this line directly after the
`creature_types = ...` line of the `[resource]` section:

```
genderless = true
```

- [ ] **Step 4: Implement the beast fields**

`core/collection/beast_instance.gd`, after `var genome := Genome.new()`:

```gdscript
## A Sex.Type; NONE exactly for genderless species.
var sex: int = Sex.Type.NONE
## Ids of the ancestors (Breeding spec §3.4), 0 = unknown. They stay when an ancestor is released.
var mother_id := 0
var father_id := 0
## Mother's mother, mother's father, father's mother, father's father.
var grandparent_ids: Array[int] = [0, 0, 0, 0]
```

Replace the doc comment, signature and genome line of `create`:

```gdscript
## A new beast of [param beast_species] at [param beast_level] (spec §6.1): a random genome (§3.3)
## with hidden defects (Breeding spec §4.4), a random sex, no known ancestors, the XP of its level
## (§5.1), the automatic training of its level (§4.3) and the species' default loadout, spelled out
## when the species has an ability pool. [param genetics]: null = the script defaults. Training
## dummies are never individual beasts.
static func create(
	beast_species: BeastSpeciesData,
	beast_level: int,
	rng: RandomNumberGenerator,
	config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig = null,
) -> BeastInstance:
```

```gdscript
	var chances := genetics if genetics != null else GeneticsConfig.new()
	beast.genome = Genome.random(rng, {}, chances.wild_broken_chance)
	beast.sex = Sex.random(beast_species, rng)
```

- [ ] **Step 5: Pass the config through**

`core/collection/starter_collection.gd`: add the parameter `genetics: GeneticsConfig = null,` after
`xp_config: XpConfig,` and pass it on:

```gdscript
		var beast := BeastInstance.create(
			species, xp_config.starter_level, rng, stat_config, xp_config, genetics
		)
```

`core/battle/battle_setup.gd`: add `genetics: GeneticsConfig = null,` as the last parameter of `resolved`,
add the sentence "[param genetics] sets their hidden defects (null = script defaults)." to its doc comment,
and change the call and `_give_instances`:

```gdscript
			_give_instances(team_copy, rng, stat_config, xp_config, genetics)
```

```gdscript
static func _give_instances(
	team: TeamSetup,
	rng: RandomNumberGenerator,
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig,
) -> void:
```

```gdscript
		var instance := BeastInstance.create(
			member.species, level, rng, stat_config, xp_config, genetics
		)
```

`battle/battle_scene.gd`, replace the `_resolved = ...` line in line 74:

```gdscript
	var genetics := load(GeneticsConfig.PATH) as GeneticsConfig
	_resolved = setup.resolved(Roster.load_species(), null, _stat_config, _xp_config, genetics)
```

`battle/session/save_slots.gd`: new member, last `_init` parameter and use in `create`:

```gdscript
var _genetics: GeneticsConfig
```

```gdscript
func _init(
	save_store: SaveStore,
	roster: Array[BeastSpeciesData],
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig = null,
) -> void:
```

```gdscript
	_genetics = genetics
```

```gdscript
	var save := StarterCollection.create_save(
		_roster, team_size, now, rng, _stat_config, _xp_config, _genetics
	)
```

`battle/session/game_session.gd`, `_ready`:

```gdscript
	slots = SaveSlots.new(
		SaveStore.new(),
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig,
		load(GeneticsConfig.PATH) as GeneticsConfig
	)
```

`ui/collection/collection_screen.gd`: member `var _genetics: GeneticsConfig` after `_xp_config`, in
`_ready` (before `_save = _load_save()`) `_genetics = load(GeneticsConfig.PATH) as GeneticsConfig`, then:

```gdscript
	return StarterCollection.create_save(
		_roster, team_size, 0, rng, _stat_config, _xp_config, _genetics
	)
```

```gdscript
	var beast := BeastInstance.create(species, level, rng, _stat_config, _xp_config, _genetics)
```

`tools/balance_sim.gd`, `_with_random_genomes`:

```gdscript
	var genetics := load(GeneticsConfig.PATH) as GeneticsConfig
	return setup.resolved([], _rng, config, xp_config, genetics)
```

- [ ] **Step 6: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_sex`, `-gselect=test_beast_origin`, then the full suite
`./scripts/test.ps1` (seeded genomes changed) — Expected: all pass. If an old test compares exact numbers
from a seeded genome, compute its expected value from the beast instead of pinning a new number.

- [ ] **Step 7: Commit**

```bash
git add core battle ui tools data/species tests
git commit -m "feat: sex, ancestry fields and hidden defects of new beasts"
```

---

### Task 5: Breeding groups

**Files:**
- Modify: `core/types/creature_type_data.gd`, `data/creature_types/*.tres` (16 files),
  `core/combat/data_validator.gd` (`validate_creature_type`), `tests/helpers/fixtures.gd`
  (`creature_type`), `tests/unit/combat/test_validate_creature_type.gd`
- Test: `tests/unit/breeding/test_breeding_group_data.gd`

- [ ] **Step 1: Write the failing tests**

`tests/unit/breeding/test_breeding_group_data.gd`:

```gdscript
extends GutTest
## Verifies that the shipped creature types have the breeding groups of the approved table
## (Breeding spec §3.1). Update this table AND the spec together.

const G = CreatureTypeData.BreedingGroup
const DIR := "res://data/creature_types/"

const EXPECTED := {
	&"plant": G.NATURE,
	&"insect": G.NATURE,
	&"beast": G.NATURE,
	&"fey": G.NATURE,
	&"dragon": G.SCALED,
	&"aquatic": G.SCALED,
	&"avian": G.SCALED,
	&"rock": G.MINERAL,
	&"construct": G.MINERAL,
	&"blaze": G.ELEMENTAL,
	&"charged": G.ELEMENTAL,
	&"frost": G.ELEMENTAL,
	&"undead": G.DARK,
	&"fiend": G.DARK,
	&"aberration": G.DARK,
	&"ooze": G.DARK,
}


func test_every_creature_type_has_its_breeding_group() -> void:
	var seen := 0
	for file in DirAccess.get_files_at(DIR):
		if not file.ends_with(".tres"):
			continue
		var type := load(DIR + file) as CreatureTypeData
		assert_true(EXPECTED.has(type.id), "%s is in the table" % type.id)
		assert_eq(type.breeding_group, EXPECTED.get(type.id), String(type.id))
		seen += 1
	assert_eq(seen, EXPECTED.size())
```

In `tests/unit/combat/test_validate_creature_type.gd` add:

```gdscript
func test_a_breeding_group_is_required() -> void:
	var t := Fx.creature_type(&"x")
	t.breeding_group = CreatureTypeData.BreedingGroup.NONE
	_assert_error(DataValidator.validate_creature_type(t), "breeding group")
```

- [ ] **Step 2: Run them**

Run: `./scripts/test.ps1 -gselect=test_breeding_group_data` and `-gselect=test_validate_creature_type` —
Expected: FAIL (`BreedingGroup` not found).

- [ ] **Step 3: Implement**

`core/types/creature_type_data.gd`, after `enum Relation`:

```gdscript
## Beasts whose types share a group can breed (Breeding spec §3.1). Stored as numbers in the data
## files: only append. NONE = not set, rejected by DataValidator.
enum BreedingGroup { NONE, NATURE, SCALED, MINERAL, ELEMENTAL, DARK }
```

and as the last export:

```gdscript
@export var breeding_group: BreedingGroup = BreedingGroup.NONE
```

Add the group to the data files (Git Bash, from the project root; each file ends with a newline):

```bash
cd data/creature_types
for t in plant insect beast fey; do echo "breeding_group = 1" >> $t.tres; done
for t in dragon aquatic avian; do echo "breeding_group = 2" >> $t.tres; done
for t in rock construct; do echo "breeding_group = 3" >> $t.tres; done
for t in blaze charged frost; do echo "breeding_group = 4" >> $t.tres; done
for t in undead fiend aberration ooze; do echo "breeding_group = 5" >> $t.tres; done
tail -n 2 *.tres
```

`core/combat/data_validator.gd`, in `validate_creature_type` after the id check:

```gdscript
	if creature_type.breeding_group == CreatureTypeData.BreedingGroup.NONE:
		errors.append("%s: breeding group is missing" % label)
```

`tests/helpers/fixtures.gd`, in `creature_type` before `return t`:

```gdscript
	t.breeding_group = CreatureTypeData.BreedingGroup.NATURE
```

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_breeding_group_data`, `-gselect=test_validate_creature_type`,
`-gselect=test_game_data`, `-gselect=test_creature_type_data_files` — Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add core/types core/combat/data_validator.gd data/creature_types tests
git commit -m "feat: breeding groups of the creature types"
```

---

### Task 6: `Kinship` and `BreedingRules`

**Files:**
- Create: `core/breeding/kinship.gd`, `core/breeding/breeding_rules.gd`
- Test: `tests/unit/breeding/test_kinship.gd`, `tests/unit/breeding/test_breeding_rules.gd`

- [ ] **Step 1: Write the failing tests**

`tests/unit/breeding/test_kinship.gd`:

```gdscript
extends GutTest
## Tests for Kinship (Breeding spec §3.4).

var _next_id := 1


func before_each() -> void:
	_next_id = 1


## A beast with the next id; a child of [param mother] and [param father] when they are given.
func _beast(mother: BeastInstance = null, father: BeastInstance = null) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.id = _next_id
	_next_id += 1
	if mother != null:
		Kinship.set_parents(beast, mother, father)
	return beast


func test_set_parents_fills_parents_and_grandparents() -> void:
	var mother := _beast(_beast(), _beast())  # 1 and 2 are created first, the mother is 3
	var father := _beast(_beast(), _beast())  # 4 and 5, the father is 6
	var child := _beast(mother, father)
	assert_eq(child.mother_id, mother.id)
	assert_eq(child.father_id, father.id)
	assert_eq(
		child.grandparent_ids,
		[mother.mother_id, mother.father_id, father.mother_id, father.father_id] as Array[int]
	)


func test_unknown_ancestors_are_never_shared() -> void:
	assert_false(Kinship.are_related(_beast(), _beast()))


func test_parent_and_grandparent() -> void:
	var grandmother := _beast()
	var mother := _beast(grandmother, _beast())
	var child := _beast(mother, _beast())
	assert_true(Kinship.are_related(child, mother))
	assert_true(Kinship.are_related(mother, child), "in both directions")
	assert_true(Kinship.are_related(child, grandmother))


func test_siblings_and_half_siblings() -> void:
	var mother := _beast()
	var father := _beast()
	var first := _beast(mother, father)
	assert_true(Kinship.are_related(first, _beast(mother, father)))
	assert_true(Kinship.are_related(first, _beast(mother, _beast())))


func test_aunt_and_first_cousin() -> void:
	var grandmother := _beast()
	var grandfather := _beast()
	var mother := _beast(grandmother, grandfather)
	var aunt := _beast(grandmother, grandfather)
	var child := _beast(mother, _beast())
	var cousin := _beast(aunt, _beast())
	assert_true(Kinship.are_related(child, aunt))
	assert_true(Kinship.are_related(child, cousin))


func test_the_parents_of_a_child_are_not_related_through_it() -> void:
	var mother := _beast()
	var father := _beast()
	_beast(mother, father)
	assert_false(Kinship.are_related(mother, father))


func test_second_cousins_do_not_count() -> void:
	var root := _beast()
	var other_root := _beast()
	var left := _beast(_beast(_beast(root, other_root), _beast()), _beast())
	var right := _beast(_beast(_beast(root, other_root), _beast()), _beast())
	assert_false(Kinship.are_related(left, right))
```

`tests/unit/breeding/test_breeding_rules.gd`:

```gdscript
extends GutTest
## Tests for BreedingRules (Breeding spec §3.1–§3.3).

const Fx = preload("res://tests/helpers/fixtures.gd")
const P = BreedingRules.Problem
const F = Sex.Type.FEMALE
const M = Sex.Type.MALE
const N = Sex.Type.NONE


func _beast(id: int, sex: int, species: BeastSpeciesData = null) -> BeastInstance:
	var beast := BeastInstance.new()
	beast.id = id
	beast.sex = sex
	beast.species = species if species != null else Fx.species()
	return beast


## A species with an own id whose only creature type is in [param group].
func _species_in(group: CreatureTypeData.BreedingGroup) -> BeastSpeciesData:
	var type := Fx.creature_type()
	type.breeding_group = group
	var species := Fx.species([type])
	species.id = StringName("species_%d" % group)
	return species


func test_female_and_male_of_one_species() -> void:
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, M)), P.NONE)
	assert_eq(BreedingRules.check(_beast(1, M), _beast(2, F)), P.NONE)


func test_the_same_beast_twice() -> void:
	var beast := _beast(1, N)
	assert_eq(BreedingRules.check(beast, beast), P.SAME_BEAST)


func test_a_parent_of_an_egg_is_bound() -> void:
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, M), [2]), P.BOUND)
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, M), [1]), P.BOUND)
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, M), [3]), P.NONE)


func test_different_species_need_a_common_group() -> void:
	var nature := _species_in(CreatureTypeData.BreedingGroup.NATURE)
	var dark := _species_in(CreatureTypeData.BreedingGroup.DARK)
	assert_eq(BreedingRules.check(_beast(1, F, nature), _beast(2, M, dark)), P.NO_COMMON_GROUP)


func test_the_same_sex_twice() -> void:
	assert_eq(BreedingRules.check(_beast(1, F), _beast(2, F)), P.SAME_SEX)
	assert_eq(BreedingRules.check(_beast(1, M), _beast(2, M)), P.SAME_SEX)


func test_genderless_beasts_fit_every_sex() -> void:
	for sex: int in [F, M, N]:
		assert_eq(BreedingRules.check(_beast(1, N), _beast(2, sex)), P.NONE)
		assert_eq(BreedingRules.check(_beast(1, sex), _beast(2, N)), P.NONE)


func test_the_first_failing_reason_is_returned() -> void:
	var nature := _species_in(CreatureTypeData.BreedingGroup.NATURE)
	var dark := _species_in(CreatureTypeData.BreedingGroup.DARK)
	assert_eq(BreedingRules.check(_beast(1, F, nature), _beast(2, F, dark), [1]), P.BOUND)
	assert_eq(BreedingRules.check(_beast(1, F, nature), _beast(2, F, dark)), P.NO_COMMON_GROUP)


func test_mother_of() -> void:
	# [sex of the first, sex of the second, whether the first is the mother]
	for row: Array in [[F, M, true], [M, F, false], [F, N, true], [N, F, false],
		[M, N, false], [N, M, true], [N, N, true]]:
		var first := _beast(1, row[0])
		var second := _beast(2, row[1])
		var expected := first if row[2] else second
		assert_same(BreedingRules.mother_of(first, second), expected, str(row))


func test_the_species_pairs_of_the_roster() -> void:
	var pairs := []
	var roster := Roster.load_species()
	for i in roster.size():
		for j in range(i + 1, roster.size()):
			var first := _beast(1, N if roster[i].genderless else F, roster[i])
			var second := _beast(2, N if roster[j].genderless else M, roster[j])
			if BreedingRules.check(first, second) == P.NONE:
				pairs.append("%s-%s" % [roster[i].id, roster[j].id])
	assert_eq(
		pairs,
		[
			"aschmotte-dornranke",
			"felsbrecher-funkenwerk",
			"funkenwerk-glutschwinge",
			"gezeitenschlund-glutschwinge",
		]
	)


func test_every_new_game_has_two_guaranteed_pairs() -> void:
	var rng := RandomNumberGenerator.new()
	for seed_value in 20:
		rng.seed = seed_value
		var save := StarterCollection.create_save(
			Roster.load_species(), 2, 0, rng, StatConfig.new(), XpConfig.new()
		)
		var by_species := {}
		for beast in save.collection.get_beasts():
			by_species[beast.species.id] = beast
		var funkenwerk: BeastInstance = by_species[&"funkenwerk"]
		assert_eq(BreedingRules.check(funkenwerk, by_species[&"glutschwinge"]), P.NONE)
		assert_eq(BreedingRules.check(funkenwerk, by_species[&"felsbrecher"]), P.NONE)
```

- [ ] **Step 2: Run them**

Run: `./scripts/test.ps1 -gselect=test_kinship` and `-gselect=test_breeding_rules` — Expected: FAIL
(`Kinship`, `BreedingRules` not declared).

- [ ] **Step 3: Implement**

`core/breeding/kinship.gd`:

```gdscript
class_name Kinship
extends RefCounted
## Ancestry and kinship of beasts (Breeding spec §3.4). Works on ids only, so released ancestors
## still count. Kinship only triggers a warning; it changes no chance.


## Makes [param mother] and [param father] the parents of [param child] and their parents its
## grandparents.
static func set_parents(
	child: BeastInstance, mother: BeastInstance, father: BeastInstance
) -> void:
	child.mother_id = mother.id
	child.father_id = father.id
	child.grandparent_ids = [
		mother.mother_id, mother.father_id, father.mother_id, father.father_id
	] as Array[int]


## Whether the sets of own id, parents and grandparents of the two beasts overlap: up to aunts,
## uncles and first cousins.
static func are_related(first: BeastInstance, second: BeastInstance) -> bool:
	var known := _family(second)
	return _family(first).any(func(id: int) -> bool: return known.has(id))


## Own id, parents and grandparents without unknown ones (0).
static func _family(beast: BeastInstance) -> Array[int]:
	var ids: Array[int] = [beast.id, beast.mother_id, beast.father_id]
	ids.append_array(beast.grandparent_ids)
	return ids.filter(func(id: int) -> bool: return id != 0)
```

`core/breeding/breeding_rules.gd`:

```gdscript
class_name BreedingRules
extends RefCounted
## Who can breed with whom, and who is the mother (Breeding spec §3.3).

## Why a pair cannot breed, in the order of the checks; NONE = the pair is valid.
enum Problem { NONE, SAME_BEAST, BOUND, NO_COMMON_GROUP, SAME_SEX }


## The first problem of the pair. [param bound_ids]: the parents of eggs that have not hatched.
static func check(
	first: BeastInstance, second: BeastInstance, bound_ids: Array[int] = []
) -> Problem:
	if first == second:
		return Problem.SAME_BEAST
	if bound_ids.has(first.id) or bound_ids.has(second.id):
		return Problem.BOUND
	if not can_mix(first.species, second.species):
		return Problem.NO_COMMON_GROUP
	if first.sex == second.sex and first.sex != Sex.Type.NONE:
		return Problem.SAME_SEX
	return Problem.NONE


## The mother of a valid pair: the female, or the genderless beast next to a male. When both are
## genderless it is [param first].
static func mother_of(first: BeastInstance, second: BeastInstance) -> BeastInstance:
	if second.sex == Sex.Type.FEMALE or first.sex == Sex.Type.MALE:
		return second
	return first


## Whether the two species are the same or share a breeding group (spec §3.1).
static func can_mix(first: BeastSpeciesData, second: BeastSpeciesData) -> bool:
	if first.id == second.id:
		return true
	for type in first.creature_types:
		for other in second.creature_types:
			if type.breeding_group == other.breeding_group:
				return true
	return false
```

- [ ] **Step 4: Run the tests** — Expected: 7 and 10 tests pass.

If `ids.filter` fails with a typed array error, build the result with a loop into an `Array[int]`.

- [ ] **Step 5: Commit**

```bash
git add core/breeding tests/unit/breeding
git commit -m "feat: breeding rules and kinship"
```

---

### Task 7: `Inheritance`

**Files:**
- Create: `core/genetics/inheritance.gd`
- Test: `tests/unit/genetics/test_inheritance.gd`, `tests/unit/genetics/test_breeding_lines.gd`

- [ ] **Step 1: Write the failing tests**

`tests/unit/genetics/test_inheritance.gd`:

```gdscript
extends GutTest
## Tests for Inheritance (Breeding spec §4.3).

const HP := &"stat_hp"

var _config: GeneticsConfig
var _rng: RandomNumberGenerator


func before_each() -> void:
	_config = GeneticsConfig.new()
	_config.mutation_chance = 0.0
	_rng = RandomNumberGenerator.new()
	_rng.seed = 31


## A full genome whose genes all have the given active and recessive allele.
func _uniform(
	active: float, recessive: float, active_broken: bool = false, recessive_broken: bool = false
) -> Genome:
	var genome := Genome.new()
	var layout := GeneGroups.layout()
	for id: StringName in layout:
		var genes: Array[Gene] = []
		for i in int(layout[id]):
			genes.append(
				Gene.new(
					Allele.new(active, active_broken), Allele.new(recessive, recessive_broken)
				)
			)
		genome.set_group(id, genes)
	return genome


func _child(mother: Genome, father: Genome) -> Genome:
	return Inheritance.child_genome(mother, father, _config, _rng)


## Every gene of [param genome].
func _all_genes(genome: Genome) -> Array[Gene]:
	var genes: Array[Gene] = []
	for id in genome.get_group_ids():
		genes.append_array(genome.get_group(id))
	return genes


func test_the_child_has_a_full_genome() -> void:
	var child := _child(_uniform(1.0, 1.0), _uniform(2.0, 2.0))
	var layout := GeneGroups.layout()
	assert_eq(child.get_group_ids().size(), layout.size())
	for id: StringName in layout:
		assert_eq(child.get_group(id).size(), layout[id], String(id))


func test_every_gene_has_one_allele_from_each_parent() -> void:
	var wrong := 0
	for gene in _all_genes(_child(_uniform(1.0, 2.0), _uniform(5.0, 6.0))):
		var low := minf(gene.active.value, gene.recessive.value)
		var high := maxf(gene.active.value, gene.recessive.value)
		if low > 2.5 or high < 4.5:
			wrong += 1
	assert_eq(wrong, 0)


func test_the_choices_are_even() -> void:
	var mother := _uniform(1.0, 2.0)
	var father := _uniform(5.0, 6.0)
	var total := 0
	var mother_active := 0
	var mothers_first := 0
	var fathers_first := 0
	for i in 50:
		for gene in _all_genes(_child(mother, father)):
			var from_mother := gene.active if gene.active.value < 4.0 else gene.recessive
			var from_father := gene.recessive if gene.active.value < 4.0 else gene.active
			total += 1
			mother_active += int(gene.active.value < 4.0)
			mothers_first += int(from_mother.value < 1.5)
			fathers_first += int(from_father.value < 5.5)
	assert_between(float(mother_active) / total, 0.46, 0.54, "which allele becomes active")
	assert_between(float(mothers_first) / total, 0.46, 0.54, "which allele the mother gives")
	assert_between(float(fathers_first) / total, 0.46, 0.54, "which allele the father gives")


func test_the_child_shares_no_allele_with_its_parents() -> void:
	var mother := _uniform(1.0, 1.0)
	var father := _uniform(5.0, 5.0)
	for gene in _all_genes(_child(mother, father)):
		gene.active.broken = true
		gene.recessive.broken = true
	for genome: Genome in [mother, father]:
		var broken := _all_genes(genome).filter(
			func(gene: Gene) -> bool: return gene.active.broken or gene.recessive.broken
		)
		assert_eq(broken.size(), 0)


func test_broken_alleles_never_heal() -> void:
	var child := _child(_uniform(1.0, 1.0, true, true), _uniform(5.0, 5.0))
	var wrong := 0
	for gene in _all_genes(child):
		# The mother gives only broken alleles: they are recessive next to the father's intact one.
		if gene.active.broken or not gene.recessive.broken or gene.active.value < 4.0:
			wrong += 1
	assert_eq(wrong, 0)


func test_two_carriers_have_a_quarter_of_defective_genes() -> void:
	var carrier := _uniform(1.0, 1.0, false, true)
	var defective := 0
	var total := 0
	for i in 50:
		for gene in _all_genes(_child(carrier, carrier)):
			defective += int(gene.is_defective())
			total += 1
	assert_between(float(defective) / total, 0.21, 0.29)


func test_the_mutation_chance_breaks_alleles() -> void:
	_config.mutation_chance = 0.1
	var broken := 0
	var total := 0
	for i in 50:
		for gene in _all_genes(_child(_uniform(1.0, 1.0), _uniform(5.0, 5.0))):
			broken += int(gene.active.broken) + int(gene.recessive.broken)
			total += 2
	assert_between(float(broken) / total, 0.08, 0.12)


func test_a_group_missing_in_a_parent_is_drawn_at_random() -> void:
	var child := _child(Genome.new(), _uniform(5.0, 5.0))
	assert_eq(child.get_group(HP).size(), GeneGroups.STAT_GENES)
	var unlike_father := _all_genes(child).filter(
		func(gene: Gene) -> bool: return not is_equal_approx(gene.active.value, 5.0)
	)
	assert_gt(unlike_father.size(), 0)
```

`tests/unit/genetics/test_breeding_lines.gd`:

```gdscript
extends GutTest
## Reproduces the defect rates of the Breeding spec §4.4 with the real genome code: defects meet in
## a line of siblings and stay hidden with fresh mates.

const LINES := 80
const GENERATIONS := 8


func _defective_stat_genes(genome: Genome) -> int:
	var count := 0
	for stat in Stat.all():
		count += genome.count_defective(GeneGroups.stat_group(stat))
	return count


## Average number of defective stat genes after GENERATIONS; [param siblings]: brother and sister
## breed in every generation, else each generation gets a new unrelated mate.
func _average_defects(siblings: bool) -> float:
	var config := GeneticsConfig.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var total := 0
	for line in LINES:
		var first := Genome.random(rng, {}, config.wild_broken_chance)
		var second := Genome.random(rng, {}, config.wild_broken_chance)
		for generation in GENERATIONS:
			var child := Inheritance.child_genome(first, second, config, rng)
			if siblings:
				second = Inheritance.child_genome(first, second, config, rng)
			else:
				second = Genome.random(rng, {}, config.wild_broken_chance)
			first = child
		total += _defective_stat_genes(first)
	return float(total) / LINES


func test_siblings_collect_defects() -> void:
	assert_between(_average_defects(true), 1.8, 3.6, "spec table: 2.7")


func test_fresh_mates_keep_defects_hidden() -> void:
	assert_lt(_average_defects(false), 0.5, "spec table: 0.2")
```

- [ ] **Step 2: Run them**

Run: `./scripts/test.ps1 -gselect=test_inheritance` and `-gselect=test_breeding_lines` — Expected: FAIL
(`Inheritance` not declared).

- [ ] **Step 3: Implement**

`core/genetics/inheritance.gd`:

```gdscript
class_name Inheritance
extends RefCounted
## Builds the genome of a child from its parents' genomes (Breeding spec §4.3).


## A full genome (GeneGroups.layout()): per gene one random allele of each parent, copied, broken
## with GeneticsConfig.mutation_chance, and active or recessive at random. Gene makes a single
## broken allele the recessive one. Groups outside the layout are not inherited.
static func child_genome(
	mother: Genome, father: Genome, config: GeneticsConfig, rng: RandomNumberGenerator
) -> Genome:
	var child := Genome.new()
	var layout := GeneGroups.layout()
	for id: StringName in layout:
		var mother_genes := mother.get_group(id)
		var father_genes := father.get_group(id)
		var genes: Array[Gene] = []
		for index in int(layout[id]):
			var from_mother := _pass_on(mother_genes, index, config, rng)
			var from_father := _pass_on(father_genes, index, config, rng)
			if rng.randf() < 0.5:
				genes.append(Gene.new(from_mother, from_father))
			else:
				genes.append(Gene.new(from_father, from_mother))
		child.set_group(id, genes)
	return child


## A new allele: a copy of one of the two alleles of gene [param index] that may break, or a random
## intact one when the parent lacks the gene. Broken alleles never heal.
static func _pass_on(
	genes: Array[Gene], index: int, config: GeneticsConfig, rng: RandomNumberGenerator
) -> Allele:
	if index >= genes.size():
		return Allele.random(rng)
	var gene := genes[index]
	var source := gene.active if rng.randf() < 0.5 else gene.recessive
	return Allele.new(source.value, source.broken or rng.randf() < config.mutation_chance)
```

- [ ] **Step 4: Run the tests** — Expected: 8 and 2 tests pass; `test_breeding_lines` takes a few seconds
at most.

- [ ] **Step 5: Commit**

```bash
git add core/genetics/inheritance.gd core/genetics/inheritance.gd.uid tests/unit/genetics
git commit -m "feat: inheritance with mutation"
```

---

### Task 8: Save format version 2 for beasts

**Files:**
- Modify: `core/collection/genome_serializer.gd`, `core/collection/beast_serializer.gd`,
  `tests/unit/collection/test_genome_serializer.gd`
- Test: `tests/unit/collection/test_beast_serializer_origin.gd`

- [ ] **Step 1: Write the failing tests**

`tests/unit/collection/test_beast_serializer_origin.gd`:

```gdscript
extends GutTest
## Tests for sex, ancestry and appearance genes in BeastSerializer (Breeding spec §8.1, §8.3).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _species: BeastSpeciesData
var _warnings: Array[String] = []


func before_each() -> void:
	_species = Fx.species_with_pool(&"pooled", 6, 4)
	_warnings = []


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	return rng


## The saved data of a level-5 male with ancestors, with [param changes] applied.
func _data(changes: Dictionary = {}) -> Dictionary:
	var beast := BeastInstance.create(_species, 5, _rng(), StatConfig.new(), XpConfig.new())
	beast.id = 9
	beast.sex = Sex.Type.MALE
	beast.mother_id = 3
	beast.father_id = 4
	beast.grandparent_ids = [1, 2, 0, 0] as Array[int]
	var data := BeastSerializer.to_data(beast)
	data.merge(changes, true)
	return data


func _load(data: Dictionary) -> BeastInstance:
	return BeastSerializer.from_data(
		data, {&"pooled": _species}, StatConfig.new(), XpConfig.new(), _warnings, _rng()
	)


func test_round_trip_keeps_sex_ancestry_and_appearance() -> void:
	var data := _data()
	assert_eq(data["sex"], "male")
	var loaded := _load(Fx.json_round_trip(data))
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.sex, Sex.Type.MALE)
	assert_eq(loaded.mother_id, 3)
	assert_eq(loaded.father_id, 4)
	assert_eq(loaded.grandparent_ids, [1, 2, 0, 0] as Array[int])
	for id in GeneGroups.appearance_groups():
		assert_eq(loaded.genome.get_group(id).size(), GeneGroups.APPEARANCE_GENES)


func test_a_missing_or_unknown_sex_is_drawn_anew() -> void:
	for raw: Variant in [null, "other", 1]:
		_warnings.clear()
		var loaded := _load(_data({"sex": raw}))
		assert_true(Sex.matches(loaded.sex, _species))
		assert_eq(_warnings.size(), 1)


func test_a_sex_that_does_not_match_the_species_is_replaced() -> void:
	var data := _data()
	_species.genderless = true
	assert_eq(_load(data).sex, Sex.Type.NONE)
	assert_eq(_warnings.size(), 1)


func test_bad_ancestor_ids_become_unknown() -> void:
	var loaded := _load(_data({"mother_id": -3, "father_id": "x"}))
	assert_eq(loaded.mother_id, 0)
	assert_eq(loaded.father_id, 0)
	assert_eq(_warnings.size(), 2)


func test_bad_grandparents_become_unknown() -> void:
	var loaded := _load(_data({"grandparent_ids": [5, -1, "x", 6]}))
	assert_eq(loaded.grandparent_ids, [5, 0, 0, 6] as Array[int])
	assert_eq(_warnings.size(), 2)
	_warnings.clear()
	loaded = _load(_data({"grandparent_ids": [5]}))
	assert_eq(loaded.grandparent_ids, [0, 0, 0, 0] as Array[int])
	assert_eq(_warnings.size(), 1)


func test_an_incomplete_appearance_group_is_filled_with_intact_genes() -> void:
	var data := _data()
	(data["genome"] as Dictionary).erase("size")
	data["genome"]["colour"] = [[1.0, true, 1.0, true]]
	var loaded := _load(data)
	assert_eq(_warnings.size(), 2)
	for id in GeneGroups.appearance_groups():
		var genes := loaded.genome.get_group(id)
		assert_eq(genes.size(), GeneGroups.APPEARANCE_GENES)
		for gene in genes:
			assert_false(gene.active.broken or gene.recessive.broken)
```

In `tests/unit/collection/test_genome_serializer.gd` change two places. A genome that is not a dictionary
now gets random appearance groups:

```gdscript
func test_not_a_dictionary_gives_no_stat_genes_with_warnings() -> void:
	var warnings: Array[String] = []
	var loaded := GenomeSerializer.from_data("nonsense", warnings)
	assert_eq(loaded.get_group_ids(), GeneGroups.appearance_groups())
	assert_gt(warnings.size(), 0)
```

(replaces `test_not_a_dictionary_gives_an_empty_genome_with_warnings`), and `_full_data` covers every group:

```gdscript
## Valid data for every group: four genes of [1, false, 1, false].
func _full_data() -> Dictionary:
	var data := {}
	var layout := GeneGroups.layout()
	for id: StringName in layout:
		var genes := []
		for i in int(layout[id]):
			genes.append([1.0, false, 1.0, false])
		data[String(id)] = genes
	return data
```

- [ ] **Step 2: Run them**

Run: `./scripts/test.ps1 -gselect=test_beast_serializer_origin` and `-gselect=test_genome_serializer` —
Expected: FAIL (too many arguments for `from_data`; appearance groups missing).

- [ ] **Step 3: Implement the genome part**

`core/collection/genome_serializer.gd`: replace `to_data`, add `genes_to_data`, and change `from_data`:

```gdscript
static func to_data(genome: Genome) -> Dictionary:
	var data := {}
	for id in genome.get_group_ids():
		data[String(id)] = genes_to_data(genome.get_group(id))
	return data


## The stored form of one group.
static func genes_to_data(genes: Array[Gene]) -> Array:
	var data := []
	for gene in genes:
		data.append(
			[gene.active.value, gene.active.broken, gene.recessive.value, gene.recessive.broken]
		)
	return data


## The genome stored in [param data]. Malformed genes are skipped, out-of-range allele values are
## clamped (by Allele), a stat group without exactly GeneGroups.STAT_GENES genes is reported, and an
## incomplete appearance group is replaced by random intact genes (Breeding spec §8.3); each problem
## adds a line to [param warnings]. Unknown groups are kept. [param rng]: null = a new one.
static func from_data(
	data: Variant, warnings: Array[String], rng: RandomNumberGenerator = null
) -> Genome:
```

The body stays the same up to the end of the loop over the stats. Before `return genome` add:

```gdscript
	_fill_appearance(genome, warnings, rng)
	return genome


static func _fill_appearance(
	genome: Genome, warnings: Array[String], rng: RandomNumberGenerator
) -> void:
	for id in GeneGroups.appearance_groups():
		var count := genome.get_group(id).size()
		if count == GeneGroups.APPEARANCE_GENES:
			continue
		warnings.append(
			(
				"genome group %s has %d genes, expected %d: drawn anew"
				% [id, count, GeneGroups.APPEARANCE_GENES]
			)
		)
		if rng == null:
			rng = RandomNumberGenerator.new()
			rng.randomize()
		genome.set_group(id, Genome.random_genes(rng, GeneGroups.APPEARANCE_GENES))
```

- [ ] **Step 4: Implement the beast part**

`core/collection/beast_serializer.gd`: in `to_data` after `"loadout": loadout,`:

```gdscript
		"sex": Sex.to_id(beast.sex),
		"mother_id": beast.mother_id,
		"father_id": beast.father_id,
		"grandparent_ids": Array(beast.grandparent_ids),
```

`from_data` gets the last parameter `rng: RandomNumberGenerator = null,` and this doc sentence: "[param rng]
draws a missing sex or appearance genes (null = a new one)." At the start of the body add:

```gdscript
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
```

Replace the genome line and add the origin before `return beast`:

```gdscript
	beast.genome = GenomeSerializer.from_data(data.get("genome"), genome_warnings, rng)
	for warning in genome_warnings:
		warnings.append("%s: %s" % [label, warning])
	_read_origin(beast, data, rng, label, warnings)
	return beast
```

New functions at the end of the file:

```gdscript
## Sex and ancestry (Breeding spec §8.3): a sex that is missing or does not fit the species is drawn
## anew, a bad ancestor id becomes unknown (0).
static func _read_origin(
	beast: BeastInstance,
	data: Dictionary,
	rng: RandomNumberGenerator,
	label: String,
	warnings: Array[String],
) -> void:
	beast.sex = Sex.from_id(data.get("sex"))
	if not Sex.matches(beast.sex, beast.species):
		warnings.append("%s: sex %s drawn anew" % [label, data.get("sex")])
		beast.sex = Sex.random(beast.species, rng)
	beast.mother_id = _ancestor_id(data.get("mother_id"), label, warnings)
	beast.father_id = _ancestor_id(data.get("father_id"), label, warnings)
	var raw: Variant = data.get("grandparent_ids")
	if not raw is Array or raw.size() != beast.grandparent_ids.size():
		warnings.append("%s: the grandparents are not a list of four ids" % label)
		return
	for index in beast.grandparent_ids.size():
		beast.grandparent_ids[index] = _ancestor_id(raw[index], label, warnings)


static func _ancestor_id(raw: Variant, label: String, warnings: Array[String]) -> int:
	var id := to_int(raw, -1)
	if id < 0:
		warnings.append("%s: ancestor id %s replaced by 0" % [label, raw])
		return 0
	return id
```

- [ ] **Step 5: Run the tests**

Run: `./scripts/test.ps1 -gselect=test_beast_serializer` (also matches `_origin` and `_nickname`),
`-gselect=test_genome_serializer`, `-gselect=test_save_serializer`, `-gselect=test_save_slots` — Expected:
all pass.

- [ ] **Step 6: Commit**

```bash
git add core/collection tests/unit/collection
git commit -m "feat: save sex, ancestry and appearance genes"
```

---

### Task 9: Old saves

**Files:**
- Create: `core/collection/save_migration.gd`
- Modify: `core/collection/save_data.gd`, `core/collection/save_serializer.gd`,
  `battle/session/game_session.gd`
- Test: `tests/unit/collection/test_save_migration.gd`, `tests/battle/test_game_session_migration.gd`

- [ ] **Step 1: Write the failing tests**

`tests/helpers/fixtures.gd`, at the end (both tests use it):

```gdscript
## [param data] (SaveSerializer.to_data) as schema version 1 wrote it: no sex, ancestry or appearance
## genes.
static func as_version_1(data: Dictionary) -> Dictionary:
	var old := data.duplicate(true)
	old["schema_version"] = 1
	for beast: Dictionary in old["beasts"]:
		for key in ["sex", "mother_id", "father_id", "grandparent_ids"]:
			beast.erase(key)
		for id in GeneGroups.appearance_groups():
			(beast["genome"] as Dictionary).erase(String(id))
	return old
```

`tests/unit/collection/test_save_migration.gd`:

```gdscript
extends GutTest
## Tests for loading schema version 1 saves (Breeding spec §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _species_by_id := {}
var _warnings: Array[String] = []


func before_each() -> void:
	_warnings = []
	_species_by_id = {}
	for species in Roster.load_species():
		_species_by_id[species.id] = species


func _old_data() -> Dictionary:
	var save := Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [2, 1], 30)
	return Fx.json_round_trip(Fx.as_version_1(SaveSerializer.to_data(save)))


func _load(data: Dictionary) -> SaveData:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	return SaveSerializer.from_data(
		data, _species_by_id, StatConfig.new(), XpConfig.new(), _warnings, rng
	)


func test_an_old_save_loads_without_warnings_and_is_marked() -> void:
	var loaded := _load(_old_data())
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.collection.size(), 3)
	assert_eq(loaded.team, [2, 1] as Array[int])
	assert_true(loaded.migrated)


func test_a_current_save_is_not_marked() -> void:
	var save := Fx.save_of(["glutschwinge"], [1])
	var loaded := _load(Fx.json_round_trip(SaveSerializer.to_data(save)))
	assert_false(loaded.migrated)
	assert_eq(SaveData.SCHEMA_VERSION, 2)


func test_the_beasts_keep_what_they_had() -> void:
	var original := Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [2, 1], 30)
	var loaded := _load(_old_data())
	for beast in original.collection.get_beasts():
		var copy := loaded.collection.find(beast.id)
		assert_eq(copy.get_ivs(), beast.get_ivs())
		assert_eq(copy.level, beast.level)
		assert_eq(copy.xp, beast.xp)
		assert_eq(copy.training, beast.training)
		assert_eq(copy.loadout, beast.loadout)


func test_the_beasts_get_a_sex_and_intact_appearance_genes() -> void:
	for beast in _load(_old_data()).collection.get_beasts():
		assert_true(Sex.matches(beast.sex, beast.species), String(beast.species.id))
		assert_eq(beast.mother_id, 0)
		assert_eq(beast.grandparent_ids, [0, 0, 0, 0] as Array[int])
		for id in GeneGroups.appearance_groups():
			var genes := beast.genome.get_group(id)
			assert_eq(genes.size(), GeneGroups.APPEARANCE_GENES)
			for gene in genes:
				assert_false(gene.active.broken or gene.recessive.broken)


func test_a_beast_of_an_unknown_species_stays_as_it_is() -> void:
	var data := _old_data()
	var stranger := {"id": 40, "species": "gone", "level": 7}
	data["beasts"].append(stranger)
	assert_eq(_load(data).unloaded_beasts, [stranger] as Array[Dictionary])


func test_the_given_data_is_not_changed() -> void:
	var data := _old_data()
	var before := data.duplicate(true)
	_load(data)
	assert_eq(data, before)
```

`tests/battle/test_game_session_migration.gd`:

```gdscript
extends GutTest
## Tests that GameSession writes a schema version 1 save once after opening it (Breeding spec §8.2).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _dir := ""
var _original_slots: SaveSlots


func before_each() -> void:
	_dir = Fx.temp_dir("migration")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir), Roster.load_species(), StatConfig.new(), XpConfig.new()
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(_path: String) -> void: pass
	var save := Fx.save_of(["glutschwinge", "dornranke", "aschmotte"], [1, 2])
	GameSession.slots.store.write(1, Fx.as_version_1(SaveSerializer.to_data(save)))


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _stored_version() -> int:
	return int((GameSession.slots.store.read(1) as Dictionary)["schema_version"])


func test_looking_at_the_slot_does_not_write() -> void:
	assert_eq(GameSession.slots.get_info(1).state, SlotInfo.State.OK)
	assert_eq(_stored_version(), 1)


func test_continue_writes_the_new_version_with_the_drawn_values() -> void:
	assert_true(GameSession.continue_game(1))
	assert_eq(_stored_version(), 2)
	assert_false(GameSession.save_data.migrated)
	var reloaded := GameSession.slots.load_save(1)
	assert_false(reloaded.migrated)
	for beast in GameSession.save_data.collection.get_beasts():
		var copy := reloaded.collection.find(beast.id)
		assert_eq(copy.sex, beast.sex)
		for id in GeneGroups.appearance_groups():
			assert_eq(copy.genome.get_value(id), beast.genome.get_value(id))
```

- [ ] **Step 2: Run them**

Run: `./scripts/test.ps1 -gselect=migration` — Expected: FAIL (`migrated` not found, too many arguments).

- [ ] **Step 3: Implement**

`core/collection/save_migration.gd`:

```gdscript
class_name SaveMigration
extends RefCounted
## Turns the data of older saves into the current schema (Breeding spec §8.2), so the serializers
## only know the current one.


## A copy of [param data] (a version 1 save with a list of beasts) in schema version 2. Every beast
## of a known species gets a random sex, unknown ancestors and random intact appearance genes;
## everything else stays. [param species_by_id]: StringName id -> BeastSpeciesData.
static func from_version_1(
	data: Dictionary, species_by_id: Dictionary, rng: RandomNumberGenerator
) -> Dictionary:
	var upgraded := data.duplicate(true)
	upgraded["schema_version"] = 2
	for raw: Variant in upgraded["beasts"]:
		if raw is Dictionary:
			var species_id := StringName(str(raw.get("species", "")))
			var species: BeastSpeciesData = species_by_id.get(species_id)
			if species != null:
				_upgrade_beast(raw, species, rng)
	return upgraded


static func _upgrade_beast(
	raw: Dictionary, species: BeastSpeciesData, rng: RandomNumberGenerator
) -> void:
	raw["sex"] = Sex.to_id(Sex.random(species, rng))
	raw["mother_id"] = 0
	raw["father_id"] = 0
	raw["grandparent_ids"] = [0, 0, 0, 0]
	var genome: Variant = raw.get("genome")
	if not genome is Dictionary:
		return  # GenomeSerializer reports it
	for id in GeneGroups.appearance_groups():
		var genes := Genome.random_genes(rng, GeneGroups.APPEARANCE_GENES)
		genome[String(id)] = GenomeSerializer.genes_to_data(genes)
```

`core/collection/save_data.gd`: set `const SCHEMA_VERSION := 2` and add after `unloaded_beasts`:

```gdscript
## Loaded from an older schema version and not written since. Not saved; GameSession writes such a
## save once after opening it, so its randomly drawn values are drawn only once.
var migrated := false
```

`core/collection/save_serializer.gd`, `from_data`: add the last parameter
`rng: RandomNumberGenerator = null,`, extend the doc comment with "A version 1 save is upgraded first
(SaveMigration). [param rng] draws values an old or damaged save lacks (null = a new one).", and after the
check of `beasts`:

```gdscript
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var migrated := version < SaveData.SCHEMA_VERSION
	if migrated:
		data = SaveMigration.from_version_1(data, species_by_id, rng)
		beasts = data["beasts"]
	var save := SaveData.new()
	save.migrated = migrated
```

(`var save := SaveData.new()` exists already; do not declare it twice.) Pass `rng` on:

```gdscript
		_load_beast(save, raw, species_by_id, stat_config, xp_config, warnings, rng)
```

`_load_beast` gets the last parameter `rng: RandomNumberGenerator,` and calls:

```gdscript
	var beast := BeastSerializer.from_data(
		raw, species_by_id, stat_config, xp_config, warnings, rng
	)
```

`battle/session/game_session.gd`, replace `_open` (the parameter must not be called `save`, that would hide
the method):

```gdscript
func _open(slot: int, opened: SaveData) -> void:
	active_slot = slot
	save_data = opened
	battle_setup = null
	if opened.migrated and save():
		opened.migrated = false
	go_to_team_select()
```

- [ ] **Step 4: Run the tests**

Run: `./scripts/test.ps1 -gselect=migration`, `-gselect=test_save_serializer`,
`-gselect=test_game_session_saves`, `-gselect=test_save_slots` — Expected: all pass.

- [ ] **Step 5: Commit**

```bash
git add core/collection battle/session/game_session.gd tests
git commit -m "feat: load version 1 saves into schema version 2"
```

---

### Task 10: Sex and new genes in the collection

**Files:**
- Modify: `ui/collection/beast_detail_panel.gd` (`show_beast`), `ui/collection/debug_panel.gd`
- Test: `tests/ui/test_beast_detail_panel.gd`, `tests/ui/test_debug_panel.gd`

- [ ] **Step 1: Write the failing tests**

`tests/ui/test_beast_detail_panel.gd`, add:

```gdscript
func test_shows_the_sex() -> void:
	_panel.show_beast(_beast, false)
	assert_string_ends_with(_panel.get_species_text(), "Genderless")
	var dragon := _save.collection.find(1)
	dragon.sex = Sex.Type.FEMALE
	_panel.show_beast(dragon, false)
	assert_string_ends_with(_panel.get_species_text(), "Female")
```

`tests/ui/test_debug_panel.gd`, add:

```gdscript
func test_the_allele_view_shows_size_and_colour() -> void:
	var beast: BeastInstance = Fx.save_of(["dornranke"], []).collection.find(1)
	_panel.show_genome(beast)
	for id in GeneGroups.appearance_groups():
		var genes := beast.genome.get_group(id)
		for index in GeneGroups.APPEARANCE_GENES:
			assert_eq(_panel.get_group_gene_text(id, index), DebugPanel.format_gene(genes[index]))
	_panel.clear_genome()
	assert_eq(_panel.get_group_gene_text(GeneGroups.SIZE, 0), "")
```

- [ ] **Step 2: Run them**

Run: `./scripts/test.ps1 -gselect=test_beast_detail_panel` and `-gselect=test_debug_panel` — Expected: FAIL.

- [ ] **Step 3: Implement**

`ui/collection/beast_detail_panel.gd`, in `show_beast`:

```gdscript
	_species.text = (
		"%s · %s · %s"
		% [
			beast.species.display_name,
			RosterTile.type_names(beast.species.creature_types),
			Sex.display_name(beast.sex),
		]
	)
```

`ui/collection/debug_panel.gd`: replace the member

```gdscript
## Group id (StringName) -> Array of Labels, one per gene.
var _gene_labels := {}
```

and these functions:

```gdscript
## Shows every gene of [param beast].
func show_genome(beast: BeastInstance) -> void:
	for id: StringName in _gene_labels:
		var genes := beast.genome.get_group(id)
		var labels: Array = _gene_labels[id]
		for index in labels.size():
			var text := format_gene(genes[index]) if index < genes.size() else ""
			(labels[index] as Label).text = text


func clear_genome() -> void:
	for labels: Array in _gene_labels.values():
		for label: Label in labels:
			label.text = ""
```

```gdscript
## The text of gene [param index] of [param stat]'s group.
func get_gene_text(stat: int, index: int) -> String:
	return get_group_gene_text(GeneGroups.stat_group(stat), index)


## The text of gene [param index] of group [param id].
func get_group_gene_text(id: StringName, index: int) -> String:
	return (_gene_labels[id][index] as Label).text


func _build_gene_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = GeneGroups.STAT_GENES + 1
	grid.add_theme_constant_override("h_separation", 16)
	for stat in Stat.all():
		_add_gene_row(grid, GeneGroups.stat_group(stat), Stat.display_name(stat))
	for id in GeneGroups.appearance_groups():
		_add_gene_row(grid, id, String(id).capitalize())
	return grid


func _add_gene_row(grid: GridContainer, id: StringName, title: String) -> void:
	var name_label := Label.new()
	name_label.text = title
	grid.add_child(name_label)
	var labels := []
	for index in GeneGroups.STAT_GENES:
		var label := Label.new()
		grid.add_child(label)
		labels.append(label)
	_gene_labels[id] = labels
```

In the class comment replace "per stat its genes" with "per group its genes".

- [ ] **Step 4: Run the tests** — Expected: all pass, also `-gselect=test_collection_screen`.

- [ ] **Step 5: Commit**

```bash
git add ui/collection tests/ui
git commit -m "feat: show sex and appearance genes in the collection"
```

---

### Task 11: Final checks

- [ ] **Step 1: Lint** — Run: `./scripts/lint.ps1 -Fix`, then `./scripts/lint.ps1` — Expected: no errors.

- [ ] **Step 2: Full suite** — Run: `./scripts/test.ps1` — Expected: all tests pass and the count grew by the
new tests.

- [ ] **Step 3: Short balance run with random genomes** — Run:
`./scripts/balance.ps1 -Runs 1 -Level 5 -RandomGenomes` — Expected: it finishes with a report and no script
errors. Nothing is tuned here.

- [ ] **Step 4: Back up the real saves before the manual check**

The version on `development` cannot read version 2 saves, and slot 1 holds a real save.

```powershell
$saves = "$env:APPDATA\Godot\app_userdata\BeastTamer\saves"
Copy-Item $saves "$saves-v1-backup" -Recurse
```

- [ ] **Step 5: Manual check** — Start the game, continue an old save, open the collection: beasts, levels
and IVs are unchanged; every beast shows a sex; the allele view shows Size and Colour. Leave and continue
again: the sexes are the same. Create some beasts with the generator: a few alleles carry a †.

- [ ] **Step 6: Commit lint fixes, if any, and stop**

Summarize for the user and ask for a test and approval. Merge into `development` only after the user says so;
then tick "Inheritance" in `ROADMAP.md`.
