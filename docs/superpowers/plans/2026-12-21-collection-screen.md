# Collection Screen Implementation Plan (Cycle 3.2, item 7)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A collection screen, reached from team select, where the player sees all own beasts, renames
them, changes their training focus and releases them. Debug builds add a beast generator and an
allele view.

**Architecture:**
- The rules live in `core/collection/` as pure logic:
  - `CollectionSort` sorts the list.
  - `NicknameRules` cleans a name.
  - `SaveData.release` refuses team members.
- `ui/collection/` holds one screen and three panels:
  - `CollectionScreen` applies the changes and autosaves.
  - `BeastListPanel`, `BeastDetailPanel` and `DebugPanel` only show data and emit signals.
- Team select stores its selection in `GameSession.battle_setup` before it opens the collection, so the
  enemy picks survive the visit.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` §6.5, §8.1, §8.3, §8.4 (with
its "Details" list), §9 item 7, §10.

> **After implementation:** the review rounds changed some details, so for these the code on the branch
> is authoritative, not the snippets below.
> - `BeastDetailPanel` emits `name_confirmed(beast, text)`. Godot's `Node` already has `renamed`, and
>   the beast is the one the name was typed for. Before `show_beast` or `clear` switch beasts, the
>   panel releases the name field's focus.
> - `DebugPanel` applies a typed level before "Create".
> - `CollectionScreen`:
>   - releases the id stored when the dialog opened (`_pending_release_id`);
>   - ignores a confirmed name for a beast that was already released;
>   - confirms a name still being typed before "Back".
> - Collection tiles are taller than `RosterTile.SIZE`.
> - `BeastSerializer` cleans loaded nicknames with `NicknameRules`.

---

## Conventions for every task

- Branch: `feature/collection-screen`, created from `development` in Task 0.
- Tests run from the project root in PowerShell. The Bash tool can call
  `powershell -NoProfile -ExecutionPolicy Bypass -File ./scripts/test.ps1 ...`.
  - One script: `./scripts/test.ps1 -gselect=<script name>`.
  - All: `./scripts/test.ps1`. The full suite takes over 2 minutes, so use a long timeout. It creates
    `.gd.uid` files for new scripts; commit them.
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits:
  - line length 100;
  - at most 20 public methods per file (tests, `before_each` and `after_each` count);
  - at most 6 returns per function;
  - member order: signals, enums, consts, static vars, exports, public vars, private vars, onready
    vars, functions.
- TDD: run every new test and watch it fail before you write the production code. Report the failure
  you saw.
- LF line endings, tabs, valid UTF-8 (`§`, `·`, `→`, `–`, `†` appear). When writing files with a
  script, write UTF-8 explicitly.
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no
  merge.
- **Tests never write to `user://saves`.** A test that checks the saved file swaps `GameSession.slots`
  for slots on a `Fx.temp_dir()` directory, the way `tests/battle/test_game_session_saves.gd` does. It
  restores everything in `after_each`.

## Design decisions (made while planning)

- **Who changes data:** only `CollectionScreen` changes the save, and it autosaves after each change.
  The panels emit signals with raw values (`name_confirmed(beast, text)` (`renamed` is taken by `Node`; the beast is the one the name was typed for), `focus_changed(stat)`,
  `release_requested()`, `create_requested(species, level)`).
- **No-op changes are not saved.** A name that cleans to the current nickname, or the current focus
  picked again, changes nothing. This matters because the name field fires on Enter *and* when it loses
  focus.
- **Selection** never rebuilds the list; only data changes do (rename, release, create, sort).
  - After a release the first beast in the shown order is selected; with no beasts, nothing.
  - The screen opens with the first beast in the shown order.
- **Team mark:** a tile of a team member gets a second detail line "In your team".
  `RosterTile.add_detail_line` adds it.
- **Selected tile:** list tiles use `toggle_mode`. The selected tile is the one pressed in.
- **Debug tools:** `CollectionScreen.show_debug_tools` starts as `OS.is_debug_build()`. Tests can set
  it to false before the screen enters the tree.
- **Back:** the button "Back (Esc)" and the built-in `ui_cancel` action (Esc) both lead to the team
  select.
- **Without a session** (scene started from the editor), the screen rolls an unsaved starter
  collection, as team select does. Nothing is written then.
- **Allele format:** `"3.25 / 1.07"` means active / recessive with two decimals. A broken allele gets a
  `†`, and a legend "† broken" sits above the grid.
- **The enemy level after a visit** comes back from the stored setup's enemy members. The enemy slots of
  `default.tres` are filled and enemy slots cannot be emptied, so the level always survives.

## File map

| File | Change |
|---|---|
| `core/collection/collection_sort.gd` | **new**: `CollectionSort` |
| `core/collection/nickname_rules.gd` | **new**: `NicknameRules` |
| `core/collection/save_data.gd` | `is_in_team`, `release` |
| `battle/session/game_session.gd` | `COLLECTION_SCENE`, `go_to_collection` |
| `ui/team_select/team_select_screen.gd` | "Collection" button |
| `ui/team_select/roster_tile.gd` | `add_detail_line` |
| `ui/collection/beast_list_panel.gd` | **new**: `BeastListPanel` |
| `ui/collection/beast_detail_panel.gd` | **new**: `BeastDetailPanel` |
| `ui/collection/debug_panel.gd` | **new**: `DebugPanel` |
| `ui/collection/collection_screen.gd`, `.tscn` | **new**: `CollectionScreen` |
| Tests | new: `tests/unit/collection/test_collection_sort.gd`, `test_nickname_rules.gd`, `test_save_data_release.gd`, `tests/ui/test_beast_list_panel.gd`, `test_beast_detail_panel.gd`, `test_debug_panel.gd`, `test_collection_screen.gd`, `test_collection_changes.gd`; changed: `tests/battle/test_game_session.gd`, `tests/ui/test_team_select_flow.gd` |
| Spec, `ROADMAP.md` | Task 7 |

---

### Task 0: Branch and baseline

- [ ] **Step 1:** Run `git checkout development` and then `git checkout -b feature/collection-screen`.
  The working tree has an unrelated change in
  `assets/models/quaternius_ultimate_monsters/Tribal_Atlas_Monsters.png.import` (editor re-import).
  Leave it alone and never stage it.
- [ ] **Step 2:** Run `./scripts/test.ps1` and note the test count: all tests should pass. Run
  `./scripts/lint.ps1`: it should report no problems.

---

### Task 1: Core rules – sorting, nicknames, release

**Files:**
- Create: `core/collection/collection_sort.gd`, `core/collection/nickname_rules.gd`
- Modify: `core/collection/save_data.gd`
- Test: `tests/unit/collection/test_collection_sort.gd`, `tests/unit/collection/test_nickname_rules.gd`,
  `tests/unit/collection/test_save_data_release.gd`

- [ ] **Step 1: Write the failing tests.**

`tests/unit/collection/test_collection_sort.gd`:

```gdscript
extends GutTest
## Tests for CollectionSort, the order of the collection screen's list (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData


func before_each() -> void:
	# Ids 1–4: Glutschwinge, Felsbrecher, Dornranke, Glutschwinge.
	_save = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke", "glutschwinge"], [])
	_save.collection.find(1).level = 9
	_save.collection.find(2).level = 30
	_save.collection.find(3).level = 9
	_save.collection.find(4).level = 9


func _ids(beasts: Array[BeastInstance]) -> Array:
	return beasts.map(func(beast: BeastInstance) -> int: return beast.id)


func test_by_level_puts_the_highest_first_then_species_then_id() -> void:
	var sorted := CollectionSort.sorted(_save.collection.get_beasts(), CollectionSort.Order.LEVEL)
	assert_eq(_ids(sorted), [2, 3, 1, 4])


func test_by_species_sorts_names_then_highest_level_then_id() -> void:
	_save.collection.find(4).level = 12
	var sorted := CollectionSort.sorted(_save.collection.get_beasts(), CollectionSort.Order.SPECIES)
	assert_eq(_ids(sorted), [3, 2, 4, 1])


func test_sorting_leaves_the_input_alone() -> void:
	var beasts := _save.collection.get_beasts()
	CollectionSort.sorted(beasts, CollectionSort.Order.LEVEL)
	assert_eq(_ids(beasts), [1, 2, 3, 4])
```

`tests/unit/collection/test_nickname_rules.gd`:

```gdscript
extends GutTest
## Tests for NicknameRules (Individual beasts spec §8.4).


func test_trims_spaces() -> void:
	assert_eq(NicknameRules.clean("  Blitz  "), "Blitz")


func test_cuts_long_names() -> void:
	var cleaned := NicknameRules.clean("Abcdefghijklmnopqrstuvwxyz")
	assert_eq(cleaned, "Abcdefghijklmnop")
	assert_eq(cleaned.length(), NicknameRules.MAX_LENGTH)


func test_no_trailing_space_after_cutting() -> void:
	assert_eq(NicknameRules.clean("Abcdefghijklmno pqr"), "Abcdefghijklmno")


func test_blank_becomes_empty() -> void:
	assert_eq(NicknameRules.clean("   "), "")
```

`tests/unit/collection/test_save_data_release.gd`:

```gdscript
extends GutTest
## Tests for SaveData.is_in_team and SaveData.release (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData


func before_each() -> void:
	_save = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [1, 0])


func test_is_in_team() -> void:
	assert_true(_save.is_in_team(1))
	assert_false(_save.is_in_team(2))
	assert_false(_save.is_in_team(0), "0 marks an empty slot, never a beast")


func test_release_removes_a_beast_outside_the_team() -> void:
	assert_true(_save.release(2))
	assert_null(_save.collection.find(2))
	assert_eq(_save.collection.size(), 2)


func test_release_refuses_a_team_member() -> void:
	assert_false(_save.release(1))
	assert_not_null(_save.collection.find(1))


func test_release_refuses_an_unknown_id() -> void:
	assert_false(_save.release(99))
	assert_eq(_save.collection.size(), 3)


func test_ids_keep_counting_up_after_a_release() -> void:
	_save.release(3)
	var stat_config := load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	var xp_config := load(XpConfig.PATH) as XpConfig
	var species := load("res://data/species/dornranke.tres") as BeastSpeciesData
	var beast := BeastInstance.create(
		species, 5, RandomNumberGenerator.new(), stat_config, xp_config
	)
	assert_eq(_save.collection.add(beast), 4)
```

- [ ] **Step 2:** Run `-gselect=test_collection_sort`, `-gselect=test_nickname_rules` and
  `-gselect=test_save_data_release`. All three should FAIL: the classes and methods do not exist yet.

- [ ] **Step 3: Implement.**

`core/collection/collection_sort.gd`:

```gdscript
class_name CollectionSort
extends RefCounted
## The orders of the collection screen's list (Individual beasts spec §8.4).

enum Order { LEVEL, SPECIES }


## A sorted copy of [param beasts]:
## LEVEL: highest level first, then species display name, then id.
## SPECIES: species display name, then highest level first, then id.
static func sorted(beasts: Array[BeastInstance], order: Order) -> Array[BeastInstance]:
	var result := beasts.duplicate()
	if order == Order.LEVEL:
		result.sort_custom(_before_by_level)
	else:
		result.sort_custom(_before_by_species)
	return result


static func _before_by_level(a: BeastInstance, b: BeastInstance) -> bool:
	if a.level != b.level:
		return a.level > b.level
	return _before_by_species_then_id(a, b)


static func _before_by_species(a: BeastInstance, b: BeastInstance) -> bool:
	if a.species.display_name != b.species.display_name:
		return a.species.display_name < b.species.display_name
	if a.level != b.level:
		return a.level > b.level
	return a.id < b.id


static func _before_by_species_then_id(a: BeastInstance, b: BeastInstance) -> bool:
	if a.species.display_name != b.species.display_name:
		return a.species.display_name < b.species.display_name
	return a.id < b.id
```

`core/collection/nickname_rules.gd`:

```gdscript
class_name NicknameRules
extends RefCounted
## What a beast's nickname may be (Individual beasts spec §8.4). An empty nickname shows the
## species' display name; duplicates are allowed.

const MAX_LENGTH := 16


## [param text] without surrounding spaces, cut to MAX_LENGTH characters.
static func clean(text: String) -> String:
	return text.strip_edges().left(MAX_LENGTH).strip_edges()
```

Append to `core/collection/save_data.gd`:

```gdscript


## Whether the beast with [param beast_id] is in the own team; never for 0 (an empty slot).
func is_in_team(beast_id: int) -> bool:
	return beast_id != 0 and team.has(beast_id)


## Releases the beast with [param beast_id] (spec §8.4): false for a team member or an unknown id.
## Ids are never handed out again.
func release(beast_id: int) -> bool:
	if is_in_team(beast_id):
		return false
	return collection.remove(beast_id)
```

- [ ] **Step 4:** Run the three test scripts again; they should PASS. Run `./scripts/lint.ps1`; it
  should be clean.

- [ ] **Step 5: Commit.**

```bash
git add core/collection/collection_sort.gd core/collection/nickname_rules.gd core/collection/save_data.gd tests/unit/collection/test_collection_sort.gd tests/unit/collection/test_nickname_rules.gd tests/unit/collection/test_save_data_release.gd
git add core/collection/*.uid tests/unit/collection/*.uid
git commit -m "feat: collection sort, nickname and release rules"
```

---

### Task 2: Navigation – GameSession and the team select "Collection" button

**Files:**
- Modify: `battle/session/game_session.gd`, `ui/team_select/team_select_screen.gd`
- Test: `tests/battle/test_game_session.gd`, `tests/ui/test_team_select_flow.gd`

- [ ] **Step 1: Write the failing tests.** Append to `tests/battle/test_game_session.gd`:

```gdscript


func test_collection_drops_a_pending_replay() -> void:
	GameSession.replay_setup = BattleSetup.new()
	GameSession.go_to_collection()
	assert_null(GameSession.replay_setup)
	assert_eq(_targets, [GameSession.COLLECTION_SCENE])
	assert_eq(GameSession.COLLECTION_SCENE, "res://ui/collection/collection_screen.tscn")
```

Append to `tests/ui/test_team_select_flow.gd`:

```gdscript


func test_the_collection_and_back_keeps_the_enemy_selection() -> void:
	var screen: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(screen)
	await wait_process_frames(1)
	screen.get_slot_card(TeamSelection.ENEMY, 0).pressed.emit()
	screen.get_roster_tile(&"felsbrecher").pressed.emit()
	screen.get_enemy_level_picker().value = 40
	screen.get_trainer_picker().item_selected.emit(2)
	screen.get_collection_button().pressed.emit()
	assert_eq(_targets, [GameSession.COLLECTION_SCENE])
	assert_not_null(GameSession.battle_setup, "the selection waits in the session")
	screen.queue_free()

	var again: TeamSelectScreen = SCREEN.instantiate()
	add_child_autofree(again)
	await wait_process_frames(1)
	assert_eq(again.get_slot_card(TeamSelection.ENEMY, 0).get_title(), "Felsbrecher")
	assert_eq(int(again.get_enemy_level_picker().value), 40)
	assert_eq(again.get_selection().trainer.resource_path, "res://data/trainers/hard.tres")
	assert_eq(again.get_slot_card(TeamSelection.OWN, 1).get_title(), "Dornranke")
```

> If `get_slot_card(...).get_title()` for an enemy member shows something other than the species name
> (e.g. a level suffix), assert what `test_team_select_screen.gd` asserts for enemy cards instead.

- [ ] **Step 2:** Run `-gselect=test_game_session` and `-gselect=test_team_select_flow`. Both should
  FAIL: `go_to_collection` and `get_collection_button` do not exist yet.

- [ ] **Step 3: Implement.**

In `battle/session/game_session.gd`, add after `SAVE_SELECT_SCENE`:

```gdscript
## The collection screen (Individual beasts spec §8.4).
const COLLECTION_SCENE := "res://ui/collection/collection_screen.tscn"
```

Add after `go_to_save_select()`:

```gdscript


## Leaves the current scene for the collection screen. The caller stores the team select's
## selection in [member battle_setup] first, so it comes back on return.
func go_to_collection() -> void:
	replay_setup = null
	_change_scene(COLLECTION_SCENE)
```

In `ui/team_select/team_select_screen.gd`:
- Add `var _collection: Button` right before `var _change_save: Button`.
- Add after `get_change_save_button()`:

```gdscript


func get_collection_button() -> Button:
	return _collection
```

- In `_build_bottom()`, insert before `_change_save = Button.new()`:

```gdscript
	_collection = Button.new()
	_collection.text = "Collection"
	# Without focus: Enter (FIGHT) must not press it.
	_collection.focus_mode = Control.FOCUS_NONE
	_collection.pressed.connect(_on_collection)
	fight_box.add_child(_collection)
```

- Add after `_on_change_save()`:

```gdscript


## Saves the own team, parks the whole selection in the session (it comes back like after a
## battle, spec §8.4) and opens the collection.
func _on_collection() -> void:
	var session := get_node_or_null(SESSION_PATH)
	if session == null:
		return
	_commit()
	session.battle_setup = _selection.to_battle_setup()
	session.go_to_collection()
```

- Update the class doc comment's last sentence to: "The own team is made of the active save's
  beasts (Individual beasts spec §8.3) and is saved after every change; "Collection" opens the
  collection screen and keeps the selection."

- [ ] **Step 4:** Run both test scripts and `-gselect=test_team_select_screen`; all should PASS. Run
  the lint; it should be clean.

- [ ] **Step 5: Commit.**

```bash
git add battle/session/game_session.gd ui/team_select/team_select_screen.gd tests/battle/test_game_session.gd tests/ui/test_team_select_flow.gd
git commit -m "feat: team select opens the collection and keeps its selection"
```

---

### Task 3: Beast list panel

**Files:**
- Modify: `ui/team_select/roster_tile.gd`
- Create: `ui/collection/beast_list_panel.gd`
- Test: `tests/ui/test_beast_list_panel.gd`

- [ ] **Step 1: Write the failing test** `tests/ui/test_beast_list_panel.gd`:

```gdscript
extends GutTest
## Tests for BeastListPanel, the collection screen's list (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData
var _panel: BeastListPanel


func before_each() -> void:
	# Ids 1–3: Glutschwinge (team), Felsbrecher (level 30), Dornranke.
	_save = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [1, 0])
	_save.collection.find(2).level = 30
	_panel = BeastListPanel.new()
	add_child_autofree(_panel)
	_panel.show_beasts(_save.collection.get_beasts(), _save.team)


func _ids() -> Array:
	return _panel.get_shown_beasts().map(func(beast: BeastInstance) -> int: return beast.id)


func test_shows_every_beast_by_level_first() -> void:
	assert_eq(_ids(), [2, 3, 1])
	assert_eq(_panel.get_tile(2).get_title(), "Felsbrecher")
	assert_false(_panel.is_empty_note_visible())


func test_the_sort_picker_switches_to_species() -> void:
	_panel.get_sort_picker().select(CollectionSort.Order.SPECIES)
	_panel.get_sort_picker().item_selected.emit(CollectionSort.Order.SPECIES)
	assert_eq(_ids(), [3, 2, 1])


func test_team_members_are_marked() -> void:
	assert_string_contains(_panel.get_tile(1).get_detail(), "In your team")
	assert_false(_panel.get_tile(2).get_detail().contains("In your team"))


func test_a_click_emits_the_beast() -> void:
	watch_signals(_panel)
	_panel.get_tile(3).pressed.emit()
	assert_signal_emitted_with_parameters(_panel, "beast_selected", [_save.collection.find(3)])


func test_select_presses_only_that_tile() -> void:
	_panel.select(3)
	assert_true(_panel.get_tile(3).button_pressed)
	assert_false(_panel.get_tile(2).button_pressed)
	_panel.select(0)
	assert_false(_panel.get_tile(3).button_pressed)


func test_the_selection_survives_a_rebuild() -> void:
	_panel.select(3)
	_panel.show_beasts(_save.collection.get_beasts(), _save.team)
	assert_true(_panel.get_tile(3).button_pressed)


func test_an_empty_collection_shows_the_note() -> void:
	var none: Array[BeastInstance] = []
	_panel.show_beasts(none, [])
	assert_true(_panel.is_empty_note_visible())
	assert_eq(_panel.get_shown_beasts().size(), 0)
```

- [ ] **Step 2:** Run `-gselect=test_beast_list_panel`. It should FAIL: `BeastListPanel` does not
  exist yet.

- [ ] **Step 3: Implement.** Append to `ui/team_select/roster_tile.gd`, after `setup_text`:

```gdscript


## Adds [param line] below the detail line (e.g. the team mark of the collection screen).
func add_detail_line(line: String) -> void:
	_detail.text += "\n" + line
```

Create `ui/collection/beast_list_panel.gd`:

```gdscript
class_name BeastListPanel
extends VBoxContainer
## The left side of the collection screen (Individual beasts spec §8.4): every own beast as a
## tile, sorted by level or species, team members marked, the selected tile pressed in. Shows
## data only: a click emits [signal beast_selected].

signal beast_selected(beast: BeastInstance)

const COLUMNS := 3
const TEAM_MARK := "In your team"

var _beasts: Array[BeastInstance] = []
var _team: Array = []
var _shown: Array[BeastInstance] = []
## Beast id -> RosterTile.
var _tiles := {}
var _selected_id := 0
var _sort := OptionButton.new()
var _grid := GridContainer.new()
var _empty := Label.new()


func _init() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var header := HBoxContainer.new()
	var title := Label.new()
	title.text = "Your beasts"
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	# Item index = CollectionSort.Order.
	_sort.add_item("Sort: Level")
	_sort.add_item("Sort: Species")
	_sort.focus_mode = Control.FOCUS_NONE
	_sort.item_selected.connect(func(_index: int) -> void: _rebuild())
	header.add_child(_sort)
	add_child(header)
	_empty.text = "No beasts"
	_empty.visible = false
	add_child(_empty)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid.columns = COLUMNS
	scroll.add_child(_grid)
	add_child(scroll)


## Shows [param beasts] in the picked order; [param team] holds the own team's beast ids
## (SaveData.team). Keeps the selected beast pressed in.
func show_beasts(beasts: Array[BeastInstance], team: Array) -> void:
	_beasts = beasts.duplicate()
	_team = team.duplicate()
	_rebuild()


## Presses in the tile of [param beast_id]; 0 = no tile.
func select(beast_id: int) -> void:
	_selected_id = beast_id
	for id: int in _tiles:
		(_tiles[id] as RosterTile).set_pressed_no_signal(id == beast_id)


## The beasts in the order they are shown.
func get_shown_beasts() -> Array[BeastInstance]:
	return _shown.duplicate()


func get_tile(beast_id: int) -> RosterTile:
	return _tiles.get(beast_id)


func get_sort_picker() -> OptionButton:
	return _sort


func is_empty_note_visible() -> bool:
	return _empty.visible


func _rebuild() -> void:
	for tile: RosterTile in _tiles.values():
		_grid.remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	_shown = CollectionSort.sorted(_beasts, _sort.selected as CollectionSort.Order)
	for beast in _shown:
		var tile := RosterTile.new()
		tile.setup_beast(beast)
		tile.toggle_mode = true
		if _team.has(beast.id):
			tile.add_detail_line(TEAM_MARK)
		tile.pressed.connect(func() -> void: beast_selected.emit(beast))
		_grid.add_child(tile)
		_tiles[beast.id] = tile
	_empty.visible = _shown.is_empty()
	select(_selected_id)
```

> `RosterTile.SIZE` (140×120) fits two detail lines. If the team mark is cut off in the manual
> check (Task 7), raise the tile's `custom_minimum_size.y` in `_rebuild`, not in `RosterTile`.
> `_team` stays a plain `Array`: tests pass `[]` and `SaveData.team` is `Array[int]`, and
> `has()` works on both.

- [ ] **Step 4:** Run `-gselect=test_beast_list_panel` and `-gselect=test_beast_tiles`; both should
  PASS. Run the lint; it should be clean.

- [ ] **Step 5: Commit.**

```bash
git add ui/team_select/roster_tile.gd ui/collection/ tests/ui/test_beast_list_panel.gd tests/ui/test_beast_list_panel.gd.uid
git commit -m "feat: collection beast list with sorting and team mark"
```

---

### Task 4: Beast detail panel

**Files:**
- Create: `ui/collection/beast_detail_panel.gd`
- Test: `tests/ui/test_beast_detail_panel.gd`

- [ ] **Step 1: Write the failing test** `tests/ui/test_beast_detail_panel.gd`:

```gdscript
extends GutTest
## Tests for BeastDetailPanel, the collection screen's beast details (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _save: SaveData
var _beast: BeastInstance
var _config: StatConfig
var _xp_config: XpConfig
var _panel: BeastDetailPanel


func before_each() -> void:
	_save = Fx.save_of(["glutschwinge", "felsbrecher"], [1, 0])
	_beast = _save.collection.find(2)
	_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	_xp_config = load(XpConfig.PATH) as XpConfig
	_panel = BeastDetailPanel.new()
	_panel.setup(_config, _xp_config)
	add_child_autofree(_panel)


func test_shows_name_species_types_and_level() -> void:
	_beast.nickname = "Brocken"
	_panel.show_beast(_beast, false)
	assert_eq(_panel.get_name_edit().text, "Brocken")
	assert_eq(_panel.get_name_edit().placeholder_text, "Felsbrecher")
	assert_eq(_panel.get_name_edit().max_length, NicknameRules.MAX_LENGTH)
	assert_string_contains(_panel.get_species_text(), "Felsbrecher")
	assert_string_contains(
		_panel.get_species_text(), RosterTile.type_names(_beast.species.creature_types)
	)
	assert_eq(_panel.get_level_text(), "Level 5")


func test_the_xp_bar_shows_the_progress_in_the_level() -> void:
	_beast.xp += 10
	_panel.show_beast(_beast, false)
	var expected := XpRules.level_progress(_beast.xp, _beast.level, _xp_config)
	assert_almost_eq(_panel.get_xp_bar().value, expected, 0.001)


func test_the_stat_table_shows_value_iv_and_training() -> void:
	_panel.show_beast(_beast, false)
	var stats := StatBlock.compute(
		_beast.species, _beast.level, _config, _beast.get_ivs(), _beast.training
	)
	for stat in Stat.all():
		var row := _panel.get_stat_row(stat)
		assert_eq(row[0], str(stats.get_value(stat)), "value of %s" % Stat.display_name(stat))
		assert_eq(row[1], str(_beast.get_ivs()[stat]))
		assert_eq(row[2], str(_beast.training[stat]))


func test_focus_picker_and_banked_points() -> void:
	_beast.training[Stat.Type.SPEED] = _config.training_max
	_beast.banked_points = 2
	_panel.show_beast(_beast, false)
	assert_eq(_panel.get_focus_picker().selected, _beast.focus)
	assert_eq(_panel.get_focus_picker().get_item_text(Stat.Type.SPEED), "Speed (full)")
	assert_eq(_panel.get_focus_picker().get_item_text(Stat.Type.HP), "HP")
	assert_eq(_panel.get_banked_text(), "Banked points: 2")


func test_picking_a_focus_emits_it() -> void:
	_panel.show_beast(_beast, false)
	watch_signals(_panel)
	_panel.get_focus_picker().item_selected.emit(Stat.Type.REFLEX)
	assert_signal_emitted_with_parameters(_panel, "focus_changed", [Stat.Type.REFLEX])


func test_enter_and_focus_loss_emit_the_name() -> void:
	_panel.show_beast(_beast, false)
	watch_signals(_panel)
	_panel.get_name_edit().text = "Brocken"
	_panel.get_name_edit().text_submitted.emit("Brocken")
	assert_signal_emitted_with_parameters(_panel, "name_confirmed", ["Brocken"])
	_panel.get_name_edit().focus_exited.emit()
	assert_signal_emit_count(_panel, "name_confirmed", 2)


func test_release_is_blocked_for_team_members() -> void:
	_panel.show_beast(_save.collection.find(1), true)
	assert_true(_panel.get_release_button().disabled)
	assert_true(_panel.is_team_note_visible())
	_panel.show_beast(_beast, false)
	assert_false(_panel.get_release_button().disabled)
	assert_false(_panel.is_team_note_visible())
	watch_signals(_panel)
	_panel.get_release_button().pressed.emit()
	assert_signal_emitted(_panel, "release_requested")


func test_clear_hides_the_details() -> void:
	_panel.show_beast(_beast, false)
	_panel.clear()
	assert_null(_panel.get_beast())
	assert_false(_panel.is_details_visible())
```

- [ ] **Step 2:** Run `-gselect=test_beast_detail_panel`. It should FAIL: the class does not exist
  yet.

- [ ] **Step 3: Implement** `ui/collection/beast_detail_panel.gd`:

```gdscript
class_name BeastDetailPanel
extends VBoxContainer
## The right side of the collection screen (Individual beasts spec §8.4): name, species, types,
## level and XP bar, the nine stats (value, IV, training), the focus and the banked points, and
## "Release". Shows data only: changes go out as signals and CollectionScreen applies them.

## The name field was confirmed (Enter or focus lost); [param text] is uncleaned.
signal name_confirmed(text: String)
## [param stat]: the Stat.Type picked as the new focus.
signal focus_changed(stat: int)
signal release_requested

const TEAM_NOTE := "In your team"

var _stat_config: StatConfig
var _xp_config: XpConfig
var _beast: BeastInstance
var _details := VBoxContainer.new()
var _name := LineEdit.new()
var _species := Label.new()
var _level := Label.new()
var _xp_bar := ProgressBar.new()
## Per Stat.Type: [value, IV, training] labels.
var _stat_labels: Array = []
var _focus := OptionButton.new()
var _banked := Label.new()
var _release := Button.new()
var _team_note := Label.new()


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.add_theme_constant_override("separation", 8)
	_details.visible = false
	add_child(_details)
	_name.max_length = NicknameRules.MAX_LENGTH
	_name.text_submitted.connect(_on_name_submitted)
	_name.focus_exited.connect(func() -> void: name_confirmed.emit(_name.text))
	_details.add_child(_name)
	_details.add_child(_species)
	_details.add_child(_level)
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = 1.0
	_xp_bar.step = 0.0
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size.y = 12
	_details.add_child(_xp_bar)
	_details.add_child(_build_stat_table())
	_details.add_child(_build_focus_row())
	_details.add_child(_banked)
	var release_row := HBoxContainer.new()
	_release.text = "Release"
	_release.focus_mode = Control.FOCUS_NONE
	_release.pressed.connect(func() -> void: release_requested.emit())
	release_row.add_child(_release)
	_team_note.text = TEAM_NOTE
	release_row.add_child(_team_note)
	_details.add_child(release_row)


## The configs for the stat table, the XP bar and the "(full)" mark. Call before show_beast.
func setup(stat_config: StatConfig, xp_config: XpConfig) -> void:
	_stat_config = stat_config
	_xp_config = xp_config


## Shows [param beast]; [param in_team] blocks "Release" (spec §8.4).
func show_beast(beast: BeastInstance, in_team: bool) -> void:
	_beast = beast
	_details.visible = true
	_name.text = beast.nickname
	_name.placeholder_text = beast.species.display_name
	_species.text = "%s · %s" % [
		beast.species.display_name, RosterTile.type_names(beast.species.creature_types)
	]
	_level.text = "Level %d" % beast.level
	_xp_bar.value = XpRules.level_progress(beast.xp, beast.level, _xp_config)
	var stats := StatBlock.compute(
		beast.species, beast.level, _stat_config, beast.get_ivs(), beast.training
	)
	var ivs := beast.get_ivs()
	for stat in Stat.all():
		var labels: Array = _stat_labels[stat]
		(labels[0] as Label).text = str(stats.get_value(stat))
		(labels[1] as Label).text = str(ivs[stat])
		(labels[2] as Label).text = str(beast.training[stat])
		var full := beast.training[stat] >= _stat_config.training_max
		_focus.set_item_text(stat, Stat.display_name(stat) + (" (full)" if full else ""))
	_focus.select(beast.focus)
	_banked.text = "Banked points: %d" % beast.banked_points
	_release.disabled = in_team
	_team_note.visible = in_team


## Shows nothing (no beast selected).
func clear() -> void:
	_beast = null
	_details.visible = false


func get_beast() -> BeastInstance:
	return _beast


func is_details_visible() -> bool:
	return _details.visible


func get_name_edit() -> LineEdit:
	return _name


func get_species_text() -> String:
	return _species.text


func get_level_text() -> String:
	return _level.text


func get_xp_bar() -> ProgressBar:
	return _xp_bar


## The texts of [param stat]'s row: value, IV, training.
func get_stat_row(stat: int) -> PackedStringArray:
	var row := PackedStringArray()
	for label: Label in _stat_labels[stat]:
		row.append(label.text)
	return row


func get_focus_picker() -> OptionButton:
	return _focus


func get_banked_text() -> String:
	return _banked.text


func get_release_button() -> Button:
	return _release


func is_team_note_visible() -> bool:
	return _team_note.visible


func _build_stat_table() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 24)
	for header in ["Stat", "Value", "IV", "Training"]:
		grid.add_child(_make_label(header))
	for stat in Stat.all():
		grid.add_child(_make_label(Stat.display_name(stat)))
		var labels := [_make_label(""), _make_label(""), _make_label("")]
		for label: Label in labels:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(label)
		_stat_labels.append(labels)
	return grid


func _build_focus_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_child(_make_label("Focus"))
	# Item index = Stat.Type.
	for stat in Stat.all():
		_focus.add_item(Stat.display_name(stat))
	_focus.focus_mode = Control.FOCUS_NONE
	_focus.item_selected.connect(func(index: int) -> void: focus_changed.emit(index))
	row.add_child(_focus)
	return row


func _on_name_submitted(text: String) -> void:
	name_confirmed.emit(text)
	# Leaving the field also emits name_confirmed; CollectionScreen ignores the unchanged repeat.
	_name.release_focus()


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label
```

> This panel has 17 public methods, under the limit of 20. `Stat.all()` is in `Stat.Type` order, so
> `_stat_labels[stat]` and the focus item index both equal the `Stat.Type` value.

- [ ] **Step 4:** Run `-gselect=test_beast_detail_panel`; it should PASS. Run the lint; it should be
  clean.

- [ ] **Step 5: Commit.**

```bash
git add ui/collection/beast_detail_panel.gd ui/collection/beast_detail_panel.gd.uid tests/ui/test_beast_detail_panel.gd tests/ui/test_beast_detail_panel.gd.uid
git commit -m "feat: collection beast details with stats, focus and release"
```

---

### Task 5: Debug panel – generator and allele view

**Files:**
- Create: `ui/collection/debug_panel.gd`
- Test: `tests/ui/test_debug_panel.gd`

- [ ] **Step 1: Write the failing test** `tests/ui/test_debug_panel.gd`:

```gdscript
extends GutTest
## Tests for DebugPanel, the generator and allele view of the collection screen (Individual
## beasts spec §8.4, debug builds only).

const Fx = preload("res://tests/helpers/fixtures.gd")

var _panel: DebugPanel


func before_each() -> void:
	var roster: Array[BeastSpeciesData] = Roster.load_species()
	roster.append(load("res://data/dummy/training_dummy.tres") as BeastSpeciesData)
	_panel = DebugPanel.new()
	_panel.setup(roster)
	add_child_autofree(_panel)


func test_the_generator_offers_every_species_but_the_dummy() -> void:
	var picker := _panel.get_species_picker()
	assert_eq(picker.item_count, Roster.load_species().size())
	for index in picker.item_count:
		assert_ne(picker.get_item_text(index), "Training Dummy")
	assert_eq(int(_panel.get_level_picker().min_value), StatFormula.MIN_LEVEL)
	assert_eq(int(_panel.get_level_picker().max_value), StatFormula.MAX_LEVEL)


func test_create_emits_species_and_level() -> void:
	var picker := _panel.get_species_picker()
	var index := -1
	for i in picker.item_count:
		if picker.get_item_text(i) == "Felsbrecher":
			index = i
	picker.select(index)
	_panel.get_level_picker().value = 30
	watch_signals(_panel)
	_panel.get_create_button().pressed.emit()
	var params: Array = get_signal_parameters(_panel, "create_requested")
	assert_eq((params[0] as BeastSpeciesData).id, &"felsbrecher")
	assert_eq(params[1], 30)


func test_format_gene_marks_broken_alleles() -> void:
	assert_eq(DebugPanel.format_gene(Gene.new(Allele.new(3.254), Allele.new(1.0))), "3.25 / 1.00")
	var broken := Gene.new(Allele.new(3.25), Allele.new(1.0, true))
	assert_eq(DebugPanel.format_gene(broken), "3.25 / 1.00†")


func test_the_allele_view_shows_four_genes_per_stat() -> void:
	var beast: BeastInstance = Fx.save_of(["dornranke"], []).collection.find(1)
	_panel.show_genome(beast)
	for stat in Stat.all():
		var genes := beast.genome.get_group(GeneGroups.stat_group(stat))
		for index in GeneGroups.STAT_GENES:
			assert_eq(_panel.get_gene_text(stat, index), DebugPanel.format_gene(genes[index]))


func test_clear_empties_the_allele_view() -> void:
	var beast: BeastInstance = Fx.save_of(["dornranke"], []).collection.find(1)
	_panel.show_genome(beast)
	_panel.clear_genome()
	assert_eq(_panel.get_gene_text(Stat.Type.HP, 0), "")
```

> Check the dummy's display name in `data/dummy/training_dummy.tres`. If it is not
> "Training Dummy", use its `display_name` in the first test.

- [ ] **Step 2:** Run `-gselect=test_debug_panel`. It should FAIL: the class does not exist yet.

- [ ] **Step 3: Implement** `ui/collection/debug_panel.gd`:

```gdscript
class_name DebugPanel
extends VBoxContainer
## The debug tools of the collection screen (Individual beasts spec §8.4), built only in debug
## builds: a generator (species and level, then "Create") and the allele view of the selected
## beast (per stat its genes, active / recessive, † = broken). Players never see alleles.

signal create_requested(species: BeastSpeciesData, level: int)

const BROKEN_MARK := "†"

var _species: Array[BeastSpeciesData] = []
var _species_picker := OptionButton.new()
var _level := SpinBox.new()
var _create := Button.new()
## Per Stat.Type: one Label per gene.
var _gene_labels: Array = []


func _init() -> void:
	add_theme_constant_override("separation", 8)
	var title := Label.new()
	title.text = "Debug"
	title.add_theme_font_size_override("font_size", 20)
	add_child(title)
	var generator := HBoxContainer.new()
	_species_picker.focus_mode = Control.FOCUS_NONE
	generator.add_child(_species_picker)
	_level.min_value = StatFormula.MIN_LEVEL
	_level.max_value = StatFormula.MAX_LEVEL
	_level.step = 1
	_level.prefix = "Level"
	generator.add_child(_level)
	_create.text = "Create"
	_create.focus_mode = Control.FOCUS_NONE
	_create.pressed.connect(_on_create)
	generator.add_child(_create)
	add_child(generator)
	var legend := Label.new()
	legend.text = "Alleles: active / recessive, %s broken" % BROKEN_MARK
	add_child(legend)
	add_child(_build_gene_grid())


## [param roster]: the species the generator offers; training dummies are left out.
func setup(roster: Array[BeastSpeciesData]) -> void:
	_species.clear()
	_species_picker.clear()
	for species in roster:
		if species.training_dummy:
			continue
		_species.append(species)
		_species_picker.add_item(species.display_name)


## Shows the stat genes of [param beast].
func show_genome(beast: BeastInstance) -> void:
	for stat in Stat.all():
		var genes := beast.genome.get_group(GeneGroups.stat_group(stat))
		var labels: Array = _gene_labels[stat]
		for index in labels.size():
			var text := format_gene(genes[index]) if index < genes.size() else ""
			(labels[index] as Label).text = text


func clear_genome() -> void:
	for labels: Array in _gene_labels:
		for label: Label in labels:
			label.text = ""


## "3.25 / 1.07": active / recessive value with two decimals; a broken allele gets a †.
static func format_gene(gene: Gene) -> String:
	return "%s / %s" % [_format_allele(gene.active), _format_allele(gene.recessive)]


func get_species_picker() -> OptionButton:
	return _species_picker


func get_level_picker() -> SpinBox:
	return _level


func get_create_button() -> Button:
	return _create


## The text of gene [param index] of [param stat]'s group.
func get_gene_text(stat: int, index: int) -> String:
	return (_gene_labels[stat][index] as Label).text


static func _format_allele(allele: Allele) -> String:
	return "%.2f%s" % [allele.value, BROKEN_MARK if allele.broken else ""]


func _build_gene_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = GeneGroups.STAT_GENES + 1
	grid.add_theme_constant_override("h_separation", 16)
	for stat in Stat.all():
		var name_label := Label.new()
		name_label.text = Stat.display_name(stat)
		grid.add_child(name_label)
		var labels := []
		for index in GeneGroups.STAT_GENES:
			var label := Label.new()
			grid.add_child(label)
			labels.append(label)
		_gene_labels.append(labels)
	return grid


func _on_create() -> void:
	if _species.is_empty():
		return
	create_requested.emit(_species[_species_picker.selected], int(_level.value))
```

> `"%.2f" % 3.254` gives `"3.25"`, so the first assert in `test_format_gene_marks_broken_alleles`
> holds.

- [ ] **Step 4:** Run `-gselect=test_debug_panel`; it should PASS. Run the lint; it should be clean.

- [ ] **Step 5: Commit.**

```bash
git add ui/collection/debug_panel.gd ui/collection/debug_panel.gd.uid tests/ui/test_debug_panel.gd tests/ui/test_debug_panel.gd.uid
git commit -m "feat: debug generator and allele view for the collection"
```

---

### Task 6: Collection screen

**Files:**
- Create: `ui/collection/collection_screen.gd`, `ui/collection/collection_screen.tscn`
- Test: `tests/ui/test_collection_screen.gd` (showing, selecting, sorting, back, debug toggle) and
  `tests/ui/test_collection_changes.gd` (rename, focus, release, generator, autosave)

- [ ] **Step 1: Write the failing tests.**

`tests/ui/test_collection_screen.gd`:

```gdscript
extends GutTest
## Tests for the collection screen: list, selection, navigation (Individual beasts spec §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/collection/collection_screen.tscn")

var _targets := []


func before_each() -> void:
	GameSession.active_slot = 0
	_targets = []
	GameSession.scene_changer = func(path: String) -> void: _targets.append(path)
	# Ids 1–3: Glutschwinge (team), Felsbrecher (level 30), Dornranke.
	GameSession.save_data = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [1, 0])
	GameSession.save_data.collection.find(2).level = 30


func after_each() -> void:
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()


func _spawn(debug_tools: bool = true) -> CollectionScreen:
	var screen: CollectionScreen = SCENE.instantiate()
	screen.show_debug_tools = debug_tools
	add_child_autofree(screen)
	await wait_process_frames(1)
	return screen


func test_the_scene_is_where_the_session_looks() -> void:
	assert_true(ResourceLoader.exists(GameSession.COLLECTION_SCENE))


func test_opens_with_the_first_beast_selected() -> void:
	var screen := await _spawn()
	assert_eq(screen.get_list().get_shown_beasts().size(), 3)
	assert_eq(screen.get_selected_beast().id, 2, "highest level first")
	assert_eq(screen.get_detail().get_beast().id, 2)
	assert_true(screen.get_list().get_tile(2).button_pressed)


func test_a_tile_selects_its_beast() -> void:
	var screen := await _spawn()
	screen.get_list().get_tile(3).pressed.emit()
	assert_eq(screen.get_selected_beast().id, 3)
	assert_eq(screen.get_detail().get_beast().id, 3)
	assert_true(screen.get_list().get_tile(3).button_pressed)
	assert_false(screen.get_list().get_tile(2).button_pressed)


func test_team_members_cannot_be_released() -> void:
	var screen := await _spawn()
	screen.get_list().get_tile(1).pressed.emit()
	assert_true(screen.get_detail().get_release_button().disabled)


func test_back_returns_to_the_team_select() -> void:
	var screen := await _spawn()
	screen.get_back_button().pressed.emit()
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_esc_returns_to_the_team_select() -> void:
	await _spawn()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await wait_process_frames(2)
	assert_eq(_targets, [GameSession.TEAM_SELECT_SCENE])


func test_debug_tools_only_when_asked() -> void:
	var with_tools := await _spawn(true)
	assert_not_null(with_tools.get_debug_panel())
	assert_eq(
		with_tools.get_debug_panel().get_gene_text(Stat.Type.HP, 0),
		DebugPanel.format_gene(with_tools.get_selected_beast().genome.get_group(&"stat_hp")[0])
	)
	var without := await _spawn(false)
	assert_null(without.get_debug_panel())


func test_without_a_session_save_it_rolls_a_starter_collection() -> void:
	GameSession.save_data = null
	var screen := await _spawn()
	assert_eq(screen.get_list().get_shown_beasts().size(), Roster.load_species().size())
```

`tests/ui/test_collection_changes.gd`:

```gdscript
extends GutTest
## Tests for the changes made on the collection screen and their autosave (Individual beasts
## spec §6.5, §8.4).

const Fx = preload("res://tests/helpers/fixtures.gd")
const SCENE := preload("res://ui/collection/collection_screen.tscn")

var _dir := ""
var _original_slots: SaveSlots
var _save: SaveData


func before_each() -> void:
	_dir = Fx.temp_dir("collection")
	_original_slots = GameSession.slots
	GameSession.slots = SaveSlots.new(
		SaveStore.new(_dir),
		Roster.load_species(),
		load(BeastActor.STAT_CONFIG_PATH) as StatConfig,
		load(XpConfig.PATH) as XpConfig
	)
	GameSession.slots.warning_sink = func(_text: String) -> void: pass
	GameSession.scene_changer = func(_path: String) -> void: pass
	# Ids 1–3: Glutschwinge (team), Felsbrecher (level 30), Dornranke.
	_save = Fx.save_of(["glutschwinge", "felsbrecher", "dornranke"], [1, 0])
	_save.collection.find(2).level = 30
	GameSession.save_data = _save
	GameSession.active_slot = 1


func after_each() -> void:
	GameSession.slots = _original_slots
	GameSession.active_slot = 0
	GameSession.save_data = null
	GameSession.battle_setup = null
	GameSession.replay_setup = null
	GameSession.scene_changer = Callable()
	Fx.remove_dir(_dir)


func _spawn() -> CollectionScreen:
	var screen: CollectionScreen = SCENE.instantiate()
	screen.show_debug_tools = true
	add_child_autofree(screen)
	await wait_process_frames(1)
	return screen


func _saved() -> SaveData:
	return GameSession.slots.load_save(1)


func _rename(screen: CollectionScreen, text: String) -> void:
	screen.get_detail().get_name_edit().text = text
	screen.get_detail().get_name_edit().text_submitted.emit(text)


func test_rename_cleans_saves_and_updates_the_tile() -> void:
	var screen := await _spawn()
	_rename(screen, "  Brocken  ")
	assert_eq(_save.collection.find(2).nickname, "Brocken")
	assert_eq(screen.get_list().get_tile(2).get_title(), "Brocken")
	assert_eq(_saved().collection.find(2).nickname, "Brocken")


func test_an_empty_name_shows_the_species() -> void:
	var screen := await _spawn()
	_rename(screen, "Brocken")
	_rename(screen, "   ")
	assert_eq(_save.collection.find(2).nickname, "")
	assert_eq(screen.get_list().get_tile(2).get_title(), "Felsbrecher")


func test_an_unchanged_name_is_not_saved() -> void:
	var screen := await _spawn()
	_rename(screen, "")
	assert_null(_saved(), "nothing changed, nothing written")


func test_a_typed_name_goes_to_its_beast_when_switching() -> void:
	var screen := await _spawn()
	var name_edit := screen.get_detail().get_name_edit()
	name_edit.grab_focus()
	await wait_process_frames(1)
	name_edit.text = "Brocken"
	screen.get_list().get_tile(3).pressed.emit()
	assert_eq(_save.collection.find(2).nickname, "Brocken", "typed for beast 2")
	assert_eq(_save.collection.find(3).nickname, "")
	assert_eq(screen.get_selected_beast().id, 3)
	assert_eq(screen.get_list().get_tile(2).get_title(), "Brocken")
	assert_true(screen.get_list().get_tile(3).button_pressed)


func test_a_new_focus_takes_the_banked_points() -> void:
	var beast := _save.collection.find(2)
	# Move two trained points to the bank, so the invariant (spec §4.2) still holds.
	beast.training[beast.focus] -= 2
	beast.banked_points = 2
	var screen := await _spawn()
	screen.get_detail().get_focus_picker().item_selected.emit(Stat.Type.REFLEX)
	assert_eq(beast.focus, Stat.Type.REFLEX)
	assert_eq(beast.training[Stat.Type.REFLEX], 2)
	assert_eq(beast.banked_points, 0)
	assert_eq(screen.get_detail().get_banked_text(), "Banked points: 0")
	assert_eq(screen.get_detail().get_stat_row(Stat.Type.REFLEX)[2], "2")
	assert_eq(_saved().collection.find(2).focus, Stat.Type.REFLEX)


func test_release_asks_first_then_removes_and_saves() -> void:
	var screen := await _spawn()
	screen.get_list().get_tile(3).pressed.emit()
	screen.get_detail().get_release_button().pressed.emit()
	assert_true(screen.get_confirm_dialog().visible)
	assert_not_null(_save.collection.find(3), "nothing happens before the confirmation")
	screen.get_confirm_dialog().confirmed.emit()
	assert_null(_save.collection.find(3))
	assert_null(screen.get_list().get_tile(3))
	assert_eq(screen.get_selected_beast().id, 2, "the first shown beast is selected")
	assert_eq(_saved().collection.size(), 2)


func test_the_generator_adds_selects_and_saves() -> void:
	var screen := await _spawn()
	var debug := screen.get_debug_panel()
	for i in debug.get_species_picker().item_count:
		if debug.get_species_picker().get_item_text(i) == "Dornranke":
			debug.get_species_picker().select(i)
	debug.get_level_picker().value = 42
	debug.get_create_button().pressed.emit()
	assert_eq(_save.collection.size(), 4)
	var created := screen.get_selected_beast()
	assert_eq(created.id, 4)
	assert_eq(created.level, 42)
	assert_eq(created.species.id, &"dornranke")
	assert_not_null(screen.get_list().get_tile(4))
	assert_eq(_saved().collection.size(), 4)
```

- [ ] **Step 2:** Run `-gselect=test_collection_screen` and `-gselect=test_collection_changes`. Both
  should FAIL: the scene does not exist yet.

- [ ] **Step 3: Implement.**

`ui/collection/collection_screen.tscn`:

```
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://ui/collection/collection_screen.gd" id="1_screen"]

[node name="CollectionScreen" type="Control"]
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
script = ExtResource("1_screen")
```

`ui/collection/collection_screen.gd`:

```gdscript
class_name CollectionScreen
extends Control
## The collection screen (Individual beasts spec §8.4): the own beasts on the left, the selected
## beast's details on the right, the debug tools below them in debug builds. The only place
## that changes the collection here: every change (name, focus, release, generator) is
## autosaved (§6.5). "Back (Esc)" returns to the team select.

## Node path of the GameSession autoload (see BattleScene.SESSION_PATH).
const SESSION_PATH := "/root/GameSession"
## Its player team sets the team size of an unsaved starter collection.
const DEFAULT_SETUP := "res://data/battles/default.tres"
const BACKGROUND := Color(0.1, 0.11, 0.14)
const MARGIN := 16

## Whether the generator and allele view are built; set before the screen enters the tree.
var show_debug_tools := OS.is_debug_build()

var _save: SaveData
var _roster: Array[BeastSpeciesData] = []
var _stat_config: StatConfig
var _xp_config: XpConfig
var _selected: BeastInstance
var _list := BeastListPanel.new()
var _detail := BeastDetailPanel.new()
var _debug: DebugPanel
var _back := Button.new()
var _confirm := ConfirmationDialog.new()


func _ready() -> void:
	_roster = Roster.load_species()
	_stat_config = load(BeastActor.STAT_CONFIG_PATH) as StatConfig
	_xp_config = load(XpConfig.PATH) as XpConfig
	_save = _load_save()
	_build()
	_refresh_list()
	var shown := _list.get_shown_beasts()
	_select(shown[0] if not shown.is_empty() else null)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()


func get_list() -> BeastListPanel:
	return _list


func get_detail() -> BeastDetailPanel:
	return _detail


## The generator and allele view; null when [member show_debug_tools] was false.
func get_debug_panel() -> DebugPanel:
	return _debug


func get_back_button() -> Button:
	return _back


func get_confirm_dialog() -> ConfirmationDialog:
	return _confirm


func get_selected_beast() -> BeastInstance:
	return _selected


## The active save, or (started without one, e.g. from the editor) a starter collection that is
## never saved.
func _load_save() -> SaveData:
	var session := get_node_or_null(SESSION_PATH)
	if session != null and session.save_data != null:
		return session.save_data
	var setup := load(DEFAULT_SETUP) as BattleSetup
	var team_size := setup.teams[maxi(setup.get_player_team(), 0)].members.size()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return StarterCollection.create_save(_roster, team_size, 0, rng, _stat_config, _xp_config)


func _build() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 24)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.beast_selected.connect(_select)
	columns.add_child(_list)
	columns.add_child(_build_right_column())
	page.add_child(columns)
	_back.text = "Back (Esc)"
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(_on_back)
	page.add_child(_back)
	_confirm.confirmed.connect(_on_release_confirmed)
	add_child(_confirm)


func _build_right_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 24)
	_detail.setup(_stat_config, _xp_config)
	_detail.name_confirmed.connect(_on_name_confirmed)
	_detail.focus_changed.connect(_on_focus_changed)
	_detail.release_requested.connect(_on_release_requested)
	column.add_child(_detail)
	if show_debug_tools:
		_debug = DebugPanel.new()
		_debug.setup(_roster)
		_debug.create_requested.connect(_on_create_requested)
		column.add_child(_debug)
	return column


## Shows [param beast] (null = none) in the details and the allele view, pressed in in the list.
func _select(beast: BeastInstance) -> void:
	_selected = beast
	_list.select(beast.id if beast != null else 0)
	if beast == null:
		_detail.clear()
		if _debug != null:
			_debug.clear_genome()
		return
	_detail.show_beast(beast, _save.is_in_team(beast.id))
	if _debug != null:
		_debug.show_genome(beast)


func _refresh_list() -> void:
	_list.show_beasts(_save.collection.get_beasts(), _save.team)


## Autosave (spec §6.5); nothing for the unsaved starter collection of a screen started
## without a save.
func _persist() -> void:
	var session := get_node_or_null(SESSION_PATH)
	if session != null and session.save_data == _save:
		session.save()


## Applies a confirmed name to [param beast], the beast it was typed for. That beast may already be
## deselected: the detail panel confirms a typed name before it switches beasts.
func _on_name_confirmed(beast: BeastInstance, text: String) -> void:
	var cleaned := NicknameRules.clean(text)
	if cleaned == beast.nickname:
		if beast == _selected:
			_detail.get_name_edit().text = cleaned
		return
	beast.nickname = cleaned
	_persist()
	_refresh_list()
	if beast == _selected:
		_select(_selected)


func _on_focus_changed(stat: int) -> void:
	if _selected == null or stat == _selected.focus:
		return
	_selected.set_focus(stat, _stat_config)
	_persist()
	_select(_selected)


func _on_release_requested() -> void:
	if _selected == null or _save.is_in_team(_selected.id):
		return
	_confirm.dialog_text = "Release %s? It is gone for good." % _selected.get_display_name()
	_confirm.popup_centered()


func _on_release_confirmed() -> void:
	if _selected == null or not _save.release(_selected.id):
		return
	_persist()
	_refresh_list()
	var shown := _list.get_shown_beasts()
	_select(shown[0] if not shown.is_empty() else null)


func _on_create_requested(species: BeastSpeciesData, level: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var beast := BeastInstance.create(species, level, rng, _stat_config, _xp_config)
	_save.collection.add(beast)
	_persist()
	_refresh_list()
	_select(beast)


func _on_back() -> void:
	var session := get_node_or_null(SESSION_PATH)
	if session != null:
		session.go_to_team_select()
```

> - `_on_name_confirmed` also writes the cleaned text back into the field when nothing changed, so
>   "  Brocken " typed over "Brocken" shows "Brocken".
> - `_on_release_confirmed` reads `_selected` as it is when "OK" is pressed. The dialog is modal, so
>   the selection cannot change while it is open.
> - In `test_an_unchanged_name_is_not_saved`, `_saved()` is null because no file was written.
>   `SaveSlots.load_save` returns null for an empty slot. If it pushes a warning, `warning_sink`
>   swallows it.

- [ ] **Step 4:** Run both test scripts; they should PASS. Then run the whole suite
  (`./scripts/test.ps1`, long timeout) and the lint; both should be clean.

- [ ] **Step 5: Commit.**

```bash
git add ui/collection/ tests/ui/test_collection_screen.gd tests/ui/test_collection_changes.gd tests/ui/*.uid
git commit -m "feat: collection screen with rename, focus, release and debug tools"
```

---

### Task 7: Manual check, docs

- [ ] **Step 1: Manual check in the editor** (`./scripts/editor.ps1`, F5). Use a test save slot.
  1. Team select: choose an enemy species, enemy level and trainer. Press "Collection".
  2. In the collection, check:
     - the list and the "In your team" marks;
     - sorting by level and by species;
     - renaming: Enter, clicking elsewhere, an empty name;
     - changing the focus;
     - releasing a beast outside the team (the confirmation comes first); for a team member the
       button is disabled;
     - the generator and the allele view.
  3. Press Esc. Team select should show the same enemy, level and trainer.
  4. Change the save and continue it again. Names, focus and the released or created beasts should
     have been kept.
  5. Note layout problems: tile height with the team mark, width of the stat table, the generator
     row. Fix small ones in the branch.
  6. Ask the user to repeat the check.
- [ ] **Step 2: Docs.**
  - In `ROADMAP.md`, tick "Collection screen".
  - In the header of `docs/superpowers/specs/2026-12-20-individual-beasts-design.md`, update the
    status only if the other items' status lines do so (follow what `feature/battle-xp` did).
  - Add `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` to CLAUDE.md's design-spec
    list only if it is missing there. It is missing today, so add it after the Cycle 3.1 spec.
- [ ] **Step 3:** Run the whole suite and the lint one last time.
- [ ] **Step 4: Commit.**

```bash
git add ROADMAP.md CLAUDE.md docs/superpowers/specs/2026-12-20-individual-beasts-design.md
git commit -m "docs: tick collection screen"
```

- [ ] **Step 5:** Stop. Summarise the work for the user and wait for "merge" (global CLAUDE.md:
  never merge without approval).
