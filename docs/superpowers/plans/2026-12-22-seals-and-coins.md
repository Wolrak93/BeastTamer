# Seals and Coins Implementation Plan (Cycle 3.4, item 1)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A save holds coins and seal stones, new and old saves start with three Cracked Seals, and won trainer
battles pay coins.

**Architecture:** `SealData` and `EconomyConfig` are data. `Inventory` holds coins and stones and is the only place
that changes them; `InventorySerializer` reads and writes it. `SaveMigration` upgrades step by step to schema
version 3. `BattleRewards.coins` computes the pay, `BattleScene` books it together with the XP.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-22-obtaining-beasts-design.md` §4 (data), §5 (coins, `Inventory`), §6.4 (result
panel), §7, §8 item 1, §9.

---

## Conventions for every task

- Branch: `feature/seals-and-coins`, created from `development`.
- One test script: `./scripts/test.ps1 -gselect=<script name>`; all: `./scripts/test.ps1`. GUT exits with 0
  even when a test script does not load: always check the number of tests, too.
- Lint: `./scripts/lint.ps1` (`-Fix` formats). Lines up to 100 characters, at most 20 public methods per file.
- TDD; LF, tabs, UTF-8; commit messages end with
  `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`. No push, no merge. Never stage
  `Tribal_Atlas_Monsters.png.import`.

## Design decisions (made while planning)

- **`EconomyConfig` is optional everywhere** (`null` = script defaults), like `GeneticsConfig` before it. The live
  values come in through `GameSession`.
- **Unknown seal ids stay in the `Inventory`.** They are written back like the others, and no screen asks for them.
- **Sealing beasts and the seal suggestion** come with `feature/binding`; nothing uses them yet.
- **Coins are only visible in the result panel** until the mage has a screen (item 2).

## File map

| File | Change |
|---|---|
| `core/items/seal_data.gd`, `core/items/seal_catalog.gd`, `data/seals/*.tres` | **new**: the four seals |
| `core/items/economy_config.gd`, `data/economy_config.tres` | **new**: pay and starting goods |
| `core/items/inventory.gd`, `core/items/inventory_serializer.gd` | **new**: coins and stones |
| `core/combat/data_validator.gd` | `validate_seals`, `validate_economy_config` |
| `core/collection/save_data.gd`, `save_serializer.gd`, `save_migration.gd`, `starter_collection.gd` | schema 3 |
| `battle/session/save_slots.gd`, `game_session.gd` | hand on the `EconomyConfig` |
| `core/progression/battle_rewards.gd`, `battle/battle_scene.gd` | coins of a won battle |
| `ui/hud/battle_result_panel.gd`, `battle_hud.gd` | "+100 coins" |

---

### Task 1: Seals, economy and inventory

- [ ] **Step 1: Failing tests**

`tests/unit/items/test_seals.gd`:

```gdscript
extends GutTest
## Tests for SealData, SealCatalog and their validation (Obtaining beasts spec §4, §5).


func _seal(id: StringName, max_level: int, price: int) -> SealData:
	var seal := SealData.new()
	seal.id = id
	seal.display_name = String(id).capitalize()
	seal.max_level = max_level
	seal.price = price
	return seal


func _errors(seals: Array[SealData]) -> int:
	return DataValidator.validate_seals(seals).size()


func test_a_seal_binds_up_to_its_maximum_level() -> void:
	var seal := _seal(&"a", 20, 100)
	assert_true(seal.can_bind(1))
	assert_true(seal.can_bind(20))
	assert_false(seal.can_bind(21))


func test_the_catalog_lists_the_seals_from_weak_to_strong() -> void:
	var seals := SealCatalog.load_seals()
	assert_eq(
		seals.map(func(seal: SealData) -> StringName: return seal.id),
		[&"cracked", &"plain", &"fine", &"royal"]
	)
	assert_eq(seals.map(func(seal: SealData) -> int: return seal.max_level), [20, 50, 100, 256])
	assert_eq(seals.map(func(seal: SealData) -> int: return seal.price), [100, 500, 1500, 3500])


func test_the_seal_data_is_valid_and_covers_every_level() -> void:
	var seals := SealCatalog.load_seals()
	assert_eq(DataValidator.validate_seals(seals), [] as Array[String])
	assert_true(seals.back().can_bind(StatFormula.MAX_LEVEL))


func test_bad_seals_are_rejected() -> void:
	assert_eq(_errors([_seal(&"a", 20, 100), _seal(&"b", 256, 200)]), 0)
	assert_gt(_errors([]), 0, "no seals")
	assert_gt(_errors([_seal(&"", 256, 100)]), 0, "no id")
	assert_gt(_errors([_seal(&"a", 20, 100), _seal(&"a", 256, 200)]), 0, "same id twice")
	assert_gt(_errors([_seal(&"a", 256, 0)]), 0, "free")
	assert_gt(_errors([_seal(&"a", 0, 10), _seal(&"b", 256, 100)]), 0, "level 0")
	assert_gt(_errors([_seal(&"a", 257, 100)]), 0, "level 257")
	assert_gt(_errors([_seal(&"a", 20, 300), _seal(&"b", 256, 200)]), 0, "stronger but cheaper")
	assert_gt(_errors([_seal(&"a", 100, 100)]), 0, "nothing binds level 256")


func test_economy_config() -> void:
	var seals := SealCatalog.load_seals()
	var live: EconomyConfig = load(EconomyConfig.PATH)
	assert_eq(DataValidator.validate_economy_config(live, seals), [] as Array[String])
	assert_eq(live.coins_per_level, 10)
	assert_eq(live.starting_coins, 0)
	assert_eq(live.starting_seals, {&"cracked": 3} as Dictionary[StringName, int])
	for bad: Array in [
		["coins_per_level", -1],
		["starting_coins", -1],
		["starting_seals", {&"gone": 1} as Dictionary[StringName, int]],
		["starting_seals", {&"cracked": -1} as Dictionary[StringName, int]],
	]:
		var config := EconomyConfig.new()
		config.set(bad[0], bad[1])
		assert_eq(DataValidator.validate_economy_config(config, seals).size(), 1, str(bad))
```

`tests/unit/items/test_inventory.gd`:

```gdscript
extends GutTest
## Tests for Inventory and InventorySerializer (Obtaining beasts spec §5, §7).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _seal: SealData
var _warnings: Array[String] = []


func before_each() -> void:
	_seal = SealData.new()
	_seal.id = &"plain"
	_seal.price = 500
	_warnings = []


func _load(data: Dictionary) -> Inventory:
	return InventorySerializer.from_data(data, _warnings)


func test_earning_adds_coins() -> void:
	var inventory := Inventory.new(20)
	inventory.earn(100)
	inventory.earn(0)
	assert_eq(inventory.get_coins(), 120)


func test_buying_with_exactly_enough_coins() -> void:
	var inventory := Inventory.new(500)
	assert_true(inventory.can_buy(_seal))
	assert_true(inventory.buy(_seal))
	assert_eq(inventory.get_coins(), 0)
	assert_eq(inventory.count_of(&"plain"), 1)


func test_one_coin_too_few_changes_nothing() -> void:
	var inventory := Inventory.new(499)
	assert_false(inventory.can_buy(_seal))
	assert_false(inventory.buy(_seal))
	assert_eq(inventory.get_coins(), 499)
	assert_eq(inventory.count_of(&"plain"), 0)


func test_using_a_seal_takes_one_and_never_goes_below_0() -> void:
	var inventory := Inventory.new(0, {&"plain": 2})
	assert_true(inventory.use(_seal))
	assert_true(inventory.use(_seal))
	assert_false(inventory.use(_seal))
	assert_eq(inventory.count_of(&"plain"), 0)


func test_the_starting_inventory() -> void:
	var config := EconomyConfig.new()
	config.starting_coins = 7
	var inventory := Inventory.starting(config)
	assert_eq(inventory.get_coins(), 7)
	assert_eq(inventory.count_of(&"cracked"), 3)
	_seal.id = &"cracked"
	inventory.use(_seal)
	assert_eq(config.starting_seals[&"cracked"], 3, "the config is not touched")


func test_round_trip_keeps_unknown_seals() -> void:
	var data := InventorySerializer.to_data(Inventory.new(1234, {&"plain": 2, &"moon": 5}))
	var loaded := _load(Fx.json_round_trip(data))
	assert_eq(_warnings, [] as Array[String])
	assert_eq(loaded.get_coins(), 1234)
	assert_eq(loaded.count_of(&"plain"), 2)
	assert_eq(InventorySerializer.to_data(loaded), data)


func test_bad_coins_become_0_with_a_warning() -> void:
	for coins: Variant in [null, -5, "many", []]:
		_warnings = []
		var data := {"coins": coins, "seals": {}}
		if coins == null:
			data.erase("coins")
		assert_eq(_load(data).get_coins(), 0, str(coins))
		assert_eq(_warnings.size(), 1, str(coins))


func test_bad_seals_become_none_with_a_warning() -> void:
	for seals: Variant in [null, [], "three"]:
		_warnings = []
		assert_eq(_load({"coins": 1, "seals": seals}).get_seals(), {}, str(seals))
		assert_eq(_warnings.size(), 1, str(seals))


func test_a_bad_count_becomes_0_with_a_warning() -> void:
	var loaded := _load({"coins": 1, "seals": {"plain": -2, "fine": "x", "cracked": 3.0}})
	assert_eq(loaded.count_of(&"plain"), 0)
	assert_eq(loaded.count_of(&"fine"), 0)
	assert_eq(loaded.count_of(&"cracked"), 3)
	assert_eq(_warnings.size(), 2)
```

- [ ] **Step 2: Implement**

`core/items/seal_data.gd`:

```gdscript
class_name SealData
extends Resource
## One kind of seal stone (Obtaining beasts spec §4). A stone binds one beast and is then used up.
## Lives in data/seals/. Checked by DataValidator.validate_seals.

## Persisted in save files: never change an id.
@export var id: StringName
@export var display_name: String
## The highest level this stone can bind.
@export_range(1, 256) var max_level: int = 1
## What the mage asks for it, in coins.
@export_range(1, 1000000) var price: int = 1


func can_bind(level: int) -> bool:
	return level <= max_level
```

`core/items/seal_catalog.gd`:

```gdscript
class_name SealCatalog
extends RefCounted
## Every kind of seal stone: the SealData in data/seals, from the weakest to the strongest.

const SEALS_DIR := "res://data/seals"


static func load_seals(dir: String = SEALS_DIR) -> Array[SealData]:
	var seals: Array[SealData] = []
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file.trim_suffix(".remap"))
		if path.ends_with(".tres"):
			seals.append(load(path) as SealData)
	seals.sort_custom(func(a: SealData, b: SealData) -> bool: return a.max_level < b.max_level)
	return seals
```

`core/items/economy_config.gd`:

```gdscript
class_name EconomyConfig
extends Resource
## Tunable economy values (Obtaining beasts spec §5). Live values: data/economy_config.tres.

## The live values.
const PATH := "res://data/economy_config.tres"

## Coins per level of every defeated enemy in a won trainer battle.
@export_range(0, 1000) var coins_per_level: int = 10

@export_group("New game")
@export_range(0, 1000000) var starting_coins: int = 0
## SealData id -> number of stones.
@export var starting_seals: Dictionary[StringName, int] = {&"cracked": 3}
```

`core/items/inventory.gd`:

```gdscript
class_name Inventory
extends RefCounted
## The coins and seal stones of one save slot (Obtaining beasts spec §5). Only its methods change
## them, so neither ever falls below 0. Ids it does not know (e.g. from a newer build) are kept.

var _coins := 0
## SealData id (StringName) -> number of stones.
var _seals := {}


## [param seals] is copied.
func _init(coins: int = 0, seals: Dictionary = {}) -> void:
	assert(coins >= 0, "Coins are never negative")
	_coins = coins
	_seals = seals.duplicate()


## What a new game starts with.
static func starting(config: EconomyConfig) -> Inventory:
	return Inventory.new(config.starting_coins, config.starting_seals)


func get_coins() -> int:
	return _coins


func earn(coins: int) -> void:
	assert(coins >= 0, "Use buy to spend coins")
	_coins += coins


## How many stones of the kind [param seal_id] there are.
func count_of(seal_id: StringName) -> int:
	return _seals.get(seal_id, 0)


## A copy: SealData id (StringName) -> number of stones.
func get_seals() -> Dictionary:
	return _seals.duplicate()


func can_buy(seal: SealData) -> bool:
	return _coins >= seal.price


## Buys one stone; false (nothing changes) when the coins do not reach.
func buy(seal: SealData) -> bool:
	if not can_buy(seal):
		return false
	_coins -= seal.price
	_seals[seal.id] = count_of(seal.id) + 1
	return true


## Uses up one stone; false when there is none.
func use(seal: SealData) -> bool:
	if count_of(seal.id) == 0:
		return false
	_seals[seal.id] = count_of(seal.id) - 1
	return true
```

`core/items/inventory_serializer.gd`:

```gdscript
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
	var count := BeastSerializer.to_int(raw, -1)
	if count < 0:
		warnings.append("%s are not a number from 0 on" % what)
		return 0
	return count
```

`data/economy_config.tres`:

```ini
[gd_resource type="Resource" script_class="EconomyConfig" format=3]

[ext_resource type="Script" path="res://core/items/economy_config.gd" id="1_economy"]

[resource]
script = ExtResource("1_economy")
```

`data/seals/cracked.tres` (the others alike: `plain` / Plain Seal / 50 / 500, `fine` / Fine Seal / 100 / 1500,
`royal` / Royal Seal / 256 / 3500):

```ini
[gd_resource type="Resource" script_class="SealData" format=3]

[ext_resource type="Script" path="res://core/items/seal_data.gd" id="1_seal"]

[resource]
script = ExtResource("1_seal")
id = &"cracked"
display_name = "Cracked Seal"
max_level = 20
price = 100
```

`core/combat/data_validator.gd`, after `validate_genetics_config`:

```gdscript
## [param seals]: every kind of seal, from weak to strong (SealCatalog.load_seals).
static func validate_seals(seals: Array[SealData]) -> Array[String]:
	var errors: Array[String] = []
	var ids := seals.map(func(seal: SealData) -> StringName: return seal.id)
	if ids.has(&""):
		errors.append("SealData: a seal has no id")
	if _has_duplicates(ids):
		errors.append("SealData: two seals have the same id")
	for index in seals.size():
		var seal := seals[index]
		if seal.max_level < StatFormula.MIN_LEVEL or seal.max_level > StatFormula.MAX_LEVEL:
			errors.append("SealData %s: max_level must be 1-%d" % [seal.id, StatFormula.MAX_LEVEL])
		if seal.price <= 0:
			errors.append("SealData %s: price must be > 0" % seal.id)
		if index > 0 and seal.price < seals[index - 1].price:
			errors.append("SealData %s: costs less than a weaker seal" % seal.id)
	if seals.is_empty() or not seals.back().can_bind(StatFormula.MAX_LEVEL):
		errors.append("SealData: no seal binds level %d" % StatFormula.MAX_LEVEL)
	return errors


## [param seals]: every kind of seal, for the ids in EconomyConfig.starting_seals.
static func validate_economy_config(config: EconomyConfig, seals: Array[SealData]) -> Array[String]:
	var errors: Array[String] = []
	if config.coins_per_level < 0:
		errors.append("EconomyConfig: coins_per_level must not be negative")
	if config.starting_coins < 0:
		errors.append("EconomyConfig: starting_coins must not be negative")
	for id in config.starting_seals:
		if not seals.any(func(seal: SealData) -> bool: return seal.id == id):
			errors.append("EconomyConfig: starting_seals has the unknown seal '%s'" % id)
		if config.starting_seals[id] < 0:
			errors.append("EconomyConfig: the number of %s seals must not be negative" % id)
	return errors
```

- [ ] **Step 3: Tests pass; commit** `feat: seal stones, coins and the inventory`

---

### Task 2: Saving

- [ ] **Step 1: Failing tests**

`tests/helpers/old_saves.gd`: `as_version_2` removes `coins` and `seals`, and `as_version_1` builds on it:

```gdscript
## [param data] (SaveSerializer.to_data) as schema version 2 wrote it: no coins and no seals.
static func as_version_2(data: Dictionary) -> Dictionary:
	var old := data.duplicate(true)
	old["schema_version"] = 2
	old.erase("coins")
	old.erase("seals")
	return old
```

`tests/unit/items/test_inventory_saving.gd`:

```gdscript
extends GutTest
## Tests for coins and seals in the save file, schema version 3 (Obtaining beasts spec §7).

const Fx = preload("res://tests/helpers/fixtures.gd")
const OldSaves = preload("res://tests/helpers/old_saves.gd")

var _warnings: Array[String] = []


func before_each() -> void:
	_warnings = []


func _data(inventory: Inventory) -> Dictionary:
	var save := Fx.save_of(["glutschwinge", "dornranke"], [1, 2])
	save.inventory = inventory
	return SaveSerializer.to_data(save)


func _load(data: Dictionary, economy: EconomyConfig = null) -> SaveData:
	var species := {}
	for entry in Roster.load_species():
		species[entry.id] = entry
	return SaveSerializer.from_data(
		Fx.json_round_trip(data), species, StatConfig.new(), XpConfig.new(), _warnings, null, economy
	)


func test_round_trip() -> void:
	var loaded := _load(_data(Inventory.new(250, {&"cracked": 1, &"royal": 2})))
	assert_eq(_warnings, [] as Array[String])
	assert_false(loaded.migrated)
	assert_eq(loaded.inventory.get_coins(), 250)
	assert_eq(loaded.inventory.count_of(&"cracked"), 1)
	assert_eq(loaded.inventory.count_of(&"royal"), 2)


func test_older_saves_get_the_starting_goods() -> void:
	var economy := EconomyConfig.new()
	economy.starting_coins = 40
	var data := _data(Inventory.new(999))
	for old: Dictionary in [OldSaves.as_version_1(data), OldSaves.as_version_2(data)]:
		var version: int = old["schema_version"]
		var loaded := _load(old, economy)
		assert_eq(_warnings, [] as Array[String], "version %d" % version)
		assert_true(loaded.migrated)
		assert_eq(loaded.inventory.get_coins(), 40)
		assert_eq(loaded.inventory.count_of(&"cracked"), 3)
		assert_eq(loaded.collection.size(), 2)


func test_a_version_2_save_keeps_the_sex_of_its_beasts() -> void:
	var save := Fx.save_of(["glutschwinge", "dornranke", "aschmotte"], [1])
	var loaded := _load(OldSaves.as_version_2(SaveSerializer.to_data(save)))
	for beast in save.collection.get_beasts():
		assert_eq(loaded.collection.find(beast.id).sex, beast.sex)


func test_a_current_save_without_the_entries_gets_nothing() -> void:
	var data := _data(Inventory.new(5))
	data.erase("coins")
	data.erase("seals")
	var loaded := _load(data)
	assert_eq(loaded.inventory.get_coins(), 0)
	assert_eq(loaded.inventory.get_seals(), {})
	assert_eq(_warnings.size(), 2)


func test_a_new_game_has_the_starting_goods() -> void:
	var rng := RandomNumberGenerator.new()
	var economy := EconomyConfig.new()
	economy.starting_coins = 12
	var save := StarterCollection.create_save(
		Roster.load_species(), 2, 0, rng, StatConfig.new(), XpConfig.new(), null, economy
	)
	assert_eq(save.inventory.get_coins(), 12)
	assert_eq(save.inventory.count_of(&"cracked"), 3)
```

`tests/unit/collection/test_save_migration.gd` and `tests/battle/test_game_session_migration.gd`: the current version is
`SaveData.SCHEMA_VERSION` (3).

- [ ] **Step 2: Implement**

`SaveData`: `SCHEMA_VERSION := 3` and

```gdscript
## Coins and seal stones (Obtaining beasts spec §5).
var inventory := Inventory.new()
```

`SaveMigration`: one entry point for all versions, and the new step

```gdscript
## A copy of [param data] (a save of schema version [param version] with a list of beasts) in the
## current schema version. [param species_by_id]: StringName id -> BeastSpeciesData.
static func upgrade(
	data: Dictionary,
	version: int,
	species_by_id: Dictionary,
	rng: RandomNumberGenerator,
	economy: EconomyConfig,
) -> Dictionary:
	var upgraded := data
	if version < 2:
		upgraded = from_version_1(upgraded, species_by_id, rng)
	return from_version_2(upgraded, economy)


## A copy of [param data] in schema version 3: with the coins and seals of a new game (Obtaining
## beasts spec §7.2).
static func from_version_2(data: Dictionary, economy: EconomyConfig) -> Dictionary:
	var upgraded := data.duplicate(true)
	upgraded["schema_version"] = 3
	upgraded.merge(InventorySerializer.to_data(Inventory.starting(economy)), true)
	return upgraded
```

`SaveSerializer`: `to_data` merges `InventorySerializer.to_data(save.inventory)`; `from_data` gets
`economy: EconomyConfig = null` as last parameter (null = script defaults), calls `SaveMigration.upgrade` and reads the
inventory. `StarterCollection.create_save` and `SaveSlots._init` get the same last parameter; `GameSession` passes
`load(EconomyConfig.PATH)`.

- [ ] **Step 3: Tests pass; commit** `feat: save coins and seal stones`

---

### Task 3: Coins for won battles

- [ ] **Step 1: Failing tests**

`tests/unit/progression/test_battle_rewards.gd`: append

```gdscript
func test_a_win_pays_coins_for_every_defeated_level() -> void:
	var economy := EconomyConfig.new()
	assert_eq(BattleRewards.coins([5, 5], true, economy), 100)
	assert_eq(BattleRewards.coins([12, 30], true, economy), 420)
	assert_eq(BattleRewards.coins([], true, economy), 0)


func test_only_a_win_pays() -> void:
	assert_eq(BattleRewards.coins([5, 5], false, EconomyConfig.new()), 0)
```

`tests/ui/test_battle_result_rewards.gd`: append

```gdscript
func test_coins_have_their_own_line() -> void:
	var ember := _beast(5, "Ember")
	var results: Array[LevelUpResult] = [Progression.award(ember, 5, StatConfig.new(), _xp)]
	_panel.show_rewards([ember] as Array[BeastInstance], results, _xp, 100)
	assert_string_contains(_panel.get_reward_text(), "+100 coins")
	_panel.show_rewards([ember] as Array[BeastInstance], results, _xp)
	assert_false(_panel.get_reward_text().contains("coins"), "no line without coins")
	await wait_process_frames(1)  # Lets the replaced rows be freed.
```

`tests/battle/test_battle_scene_xp.gd`: append

```gdscript
func test_a_win_pays_coins_saves_and_shows_them() -> void:
	var before := GameSession.save_data.inventory.get_coins()
	var scene := await _spawn(_setup(5))
	_end(scene, 1, 0)
	assert_eq(GameSession.save_data.inventory.get_coins(), before + 50)
	assert_eq(GameSession.slots.load_save(1).inventory.get_coins(), before + 50, "saved")
	assert_string_contains(_hud(scene).get_result_panel().get_reward_text(), "+50 coins")


func test_a_loss_and_a_draw_pay_nothing() -> void:
	var before := GameSession.save_data.inventory.get_coins()
	for winner: int in [1, BattleRules.DRAW]:
		var scene := await _spawn(_setup(5))
		for actor in (scene.get_node("BattleManager") as BattleManager).get_actors():
			actor.state.apply_damage(999999)
		_end(scene, 0, winner)
		assert_false(_hud(scene).get_result_panel().get_reward_text().contains("coins"))
	assert_eq(GameSession.save_data.inventory.get_coins(), before)
```

- [ ] **Step 2: Implement**

`BattleRewards`:

```gdscript
## The coins for a battle against a trainer (Obtaining beasts spec §5): only a win pays, for every
## level in [param defeated].
static func coins(defeated: Array[int], won: bool, economy: EconomyConfig) -> int:
	var total := 0
	if won:
		for level in defeated:
			total += level * economy.coins_per_level
	return total
```

`BattleScene._award_xp` becomes `_award`: it also earns the coins before the save is written and passes them to
`BattleHud.show_rewards(beasts, results, xp_config, coins)`. `BattleResultPanel.show_rewards` adds the line "+100 coins"
above the XP rows when there are any.

- [ ] **Step 3: Tests pass; commit** `feat: beaten trainers pay coins`

---

### Task 4: Final checks

- [ ] **Step 1:** Lint clean; full suite passes and grew by the new tests.
- [ ] **Step 2:** On a copy of a real old save: open it, win a battle, check coins and seals in the file. Never touch
  the real save. Screenshot of the result panel.
- [ ] **Step 3:** Review the branch against the spec; fix what is confirmed.
- [ ] **Step 4:** Summarize, ask the user to test, and wait for approval before merging and ticking
  "Seals and coins" in `ROADMAP.md`.
