# New Abilities Implementation Plan (Cycle 2, item 4)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The 18 abilities of spec §8 exist as data; every beast has an ability pool of 6 and a
default loadout of 4 (the old 3 + the ★ ability on R); the R key and bar slot are covered by tests;
a heal-heavy AI battle provably ends.

**Architecture:** Pure data work plus tests. Abilities are `data/abilities/*.tres` (`AbilityData`),
species pools and default loadouts live in `data/species/*.tres` (`ability_pool`, `specials`). The R
key (`ability_4`) and the fourth bar slot already work for 4 specials (`PlayerCommander` and
`AbilityBar` loop over `ABILITY_ACTIONS`); this plan only adds tests for them.

**Tech Stack:** Godot 4.8 / GDScript, GUT 9.7.1, gdtoolkit.

**Spec:** `docs/superpowers/specs/2026-12-18-team-building-design.md` §8 and §11 item 4.

---

## Conventions for every task

- Branch: `feature/new-abilities` (already created from `development`).
- Tests from the project root (PowerShell, or `powershell -NoProfile -File ...` from Bash):
  - one script: `./scripts/test.ps1 -gselect=<script name>`
  - all: `./scripts/test.ps1` (runs `--import` first; commit new `.gd.uid` files)
- Lint: `./scripts/lint.ps1` (`-Fix` auto-formats). Limits: line length 100, at most 20 public methods
  per file (test functions and `before_each` count), at most 6 returns per function.
- TDD: run every new test and watch it fail before adding the data / code.
- LF line endings, tabs in `.gd`, valid UTF-8. Commit messages end with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. No push, no merge.

## Enum numbers used in `.tres` files

`.tres` files store enums as numbers:

| Enum | Values |
|---|---|
| `DamageType.Type` | SLASHING 0, PIERCING 1, BLUDGEONING 2, FIRE 3, COLD 4, LIGHTNING 5, ACID 6, POISON 7, SONIC 8, NECROTIC 9, RADIANT 10, PSYCHIC 11 |
| `AbilityData.Shape` | SINGLE 0, PROJECTILE 1, CONE 2, CIRCLE 3, DASH 4, SELF 5 |
| `AbilityData.Effect` | NONE 0, IMMOBILIZE 1, TAUNT 2, SHIELD 3, BUFF 4, HEAL 5, SLOW 6, KNOCKBACK 7, WEAKEN 8 |

Defaults (omit the line when the value equals the default): `shape = 0`, `reach = 2.0`,
`area_size = 0.0`, `cone_angle = 60.0`, `projectile_speed = 0.0`, `wind_up = 0.0`, `effect = 0`,
`effect_duration = 0.0`, `effect_magnitude = 0.0`, `power = 0.0`, `damage_types = []`.
Check these against `core/combat/ability_data.gd` before writing files.

## File map

| File | Change |
|---|---|
| `data/abilities/<id>.tres` × 18 | **new** abilities |
| `data/species/*.tres` × 6 | pool of 6, default loadout of 4 |
| `tests/unit/data/test_game_data.gd` | pool 6 / loadout 4, every new effect used, ★ on R |
| `tests/ui/test_ability_bar.gd` | fourth special on R |
| `tests/ui/test_player_commander.gd` | R key orders the fourth special |
| `tests/battle/test_ai_battle_smoke.gd` | heal-heavy AI battle ends |

---

### Task 1: The 18 abilities, pools and default loadouts

**Files:**
- Create: 18 files in `data/abilities/`
- Modify: the 6 files in `data/species/`, `tests/unit/data/test_game_data.gd`

- [ ] **Step 1: Write the failing tests**

In `tests/unit/data/test_game_data.gd`:

In `test_roster_species_are_valid_and_complete` replace
`assert_eq(species.specials.size(), 3, "%s: Q/W/E specials" % species.id)` with:

```gdscript
		assert_eq(
			species.specials.size(), BeastSpeciesData.MAX_SPECIALS, "%s: Q/W/E/R" % species.id
		)
		assert_eq(
			species.ability_pool.size(), BeastSpeciesData.MAX_POOL, "%s: pool" % species.id
		)
```

and append these tests:

```gdscript
## Spec §8: the ★ ability of every beast joins its default loadout on R.
func test_default_loadouts_end_with_the_starred_ability() -> void:
	var starred := {
		&"glutschwinge": &"thunder_roar",
		&"felsbrecher": &"rallying_stomp",
		&"dornranke": &"bramble_snare",
		&"aschmotte": &"withering_curse",
		&"gezeitenschlund": &"water_jet",
		&"funkenwerk": &"repulsor_pulse",
	}
	for species: BeastSpeciesData in _load_all("res://data/species"):
		assert_eq(species.specials[-1].id, starred[species.id], str(species.id))


func test_every_new_effect_is_used_by_an_ability() -> void:
	var used := {}
	for ability: AbilityData in _load_all("res://data/abilities"):
		used[ability.effect] = true
	for effect: AbilityData.Effect in [
		AbilityData.Effect.HEAL,
		AbilityData.Effect.SLOW,
		AbilityData.Effect.KNOCKBACK,
		AbilityData.Effect.WEAKEN,
	]:
		assert_true(used.has(effect), "effect %d is used" % effect)
```

(`_load_all` already exists in the file; check its signature and that it returns the loaded resources.
If the file would exceed 20 public functions, report it instead of splitting on your own.)

- [ ] **Step 2: Run them to verify they fail**

Run: `./scripts/test.ps1 -gselect=test_game_data`
Expected: FAIL: specials size 3 ≠ 4, pool 3 ≠ 6, starred ability missing, effects unused.

- [ ] **Step 3: Write the 18 ability files**

Format, as in the existing files (example: `data/abilities/wing_gust.tres`):

```
[gd_resource type="Resource" script_class="AbilityData" format=3]

[ext_resource type="Script" path="res://core/combat/ability_data.gd" id="1_ability"]

[resource]
script = ExtResource("1_ability")
id = &"wing_gust"
display_name = "Wing Gust"
damage_types = Array[int]([2])
power = 8.0
cooldown = 9.0
wind_up = 0.7
shape = 2
reach = 0.0
area_size = 5.0
effect = 7
effect_magnitude = 3.0
```

Write one file per row. Columns are the field values; "–" means: leave the field out (default).
Melee reach is 2.2 as in Cycle 1. Areas "around itself" have `reach = 0.0`. Heals have no damage
types, power 0 and no duration.

| id | display_name | shape | damage_types | power | cooldown | wind_up | reach | area_size | cone_angle | projectile_speed | effect | effect_duration | effect_magnitude |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| wing_gust | Wing Gust | 2 | [2] | 8 | 9 | 0.7 | 0 | 5 | – | – | 7 | – | 3.0 |
| thunder_roar | Thunder Roar | 3 | [8] | 12 | 11 | 0.8 | 0 | 4 | – | – | 8 | 5.0 | 0.25 |
| cauterize | Cauterize | 5 | – | – | 16 | 0.3 | 0 | – | – | – | 5 | – | 0.25 |
| boulder_toss | Boulder Toss | 1 | [2] | 14 | 7 | 0.4 | 9 | – | – | 14 | – | – | – |
| shoulder_charge | Shoulder Charge | 4 | [2] | 12 | 9 | 0.2 | 7 | – | – | – | 7 | – | 3.0 |
| rallying_stomp | Rallying Stomp | 3 | – | – | 15 | 0.5 | 0 | 5 | – | – | 5 | – | 0.15 |
| bramble_snare | Bramble Snare | 3 | [1] | 8 | 10 | 0.8 | 8 | 2.5 | – | – | 6 | 4.0 | 0.4 |
| caustic_seed | Caustic Seed | 1 | [6] | 13 | 7 | 0.3 | 9 | – | – | 14 | – | – | – |
| sap_mend | Sap Mend | 3 | – | – | 14 | 0.5 | 0 | 5 | – | – | 5 | – | 0.2 |
| withering_curse | Withering Curse | 0 | [9] | 6 | 11 | 0.4 | 7 | – | – | – | 8 | 5.0 | 0.3 |
| numbing_sting | Numbing Sting | 0 | [7] | 12 | 7 | 0.3 | 2.2 | – | – | – | 6 | 3.0 | 0.4 |
| chill_touch | Chill Touch | 0 | [4] | 15 | 6 | 0.3 | 2.2 | – | – | – | – | – | – |
| water_jet | Water Jet | 1 | [2] | 12 | 9 | 0.4 | 9 | – | – | 16 | 7 | – | 2.5 |
| chilling_mist | Chilling Mist | 3 | [4] | 8 | 10 | 0.8 | 7 | 3 | – | – | 6 | 4.0 | 0.4 |
| crushing_pressure | Crushing Pressure | 0 | [2] | 10 | 9 | 0.4 | 2.2 | – | – | – | 8 | 4.0 | 0.25 |
| repulsor_pulse | Repulsor Pulse | 3 | [5] | 8 | 10 | 0.6 | 0 | 3 | – | – | 7 | – | 3.5 |
| sonic_screech | Sonic Screech | 2 | [8] | 12 | 10 | 0.7 | 0 | 5 | 60 | – | 6 | 3.0 | 0.3 |
| self_repair | Self-Repair | 5 | – | – | 16 | 0.3 | 0 | – | – | – | 5 | – | 0.25 |

Write floats with a decimal point (`power = 8.0`, `reach = 2.2`). For `reach`, write the line only when
it differs from the default `2.0` (so write `reach = 0.0` for areas around the caster and SELF, as the
existing files do).

- [ ] **Step 4: Pools and default loadouts**

In each `data/species/<id>.tres`: add an `[ext_resource type="Resource" path="res://data/abilities/<new>.tres" id="..."]`
line per new ability (unique ids in the file, next to the existing ability ext_resources), then:
- `ability_pool` = the 3 existing specials followed by the species' 3 new abilities (table order below);
- `specials` = the 3 existing specials followed by the ★ ability.

| Species | New abilities (pool order) | ★ (R slot) |
|---|---|---|
| glutschwinge | wing_gust, thunder_roar, cauterize | thunder_roar |
| felsbrecher | boulder_toss, shoulder_charge, rallying_stomp | rallying_stomp |
| dornranke | bramble_snare, caustic_seed, sap_mend | bramble_snare |
| aschmotte | withering_curse, numbing_sting, chill_touch | withering_curse |
| gezeitenschlund | water_jet, chilling_mist, crushing_pressure | water_jet |
| funkenwerk | repulsor_pulse, sonic_screech, self_repair | repulsor_pulse |

Do the edits with a small python script (utf-8, newline='') rather than by hand, and print the
resulting `ability_pool` / `specials` lines to check them.

- [ ] **Step 5: Run the tests to verify they pass**

Run: `./scripts/test.ps1 -gselect=test_game_data` (all pass; `test_abilities_are_valid` runs the
validator on every new file, `test_ability_ids_are_unique_and_match_file_names` checks the ids).
Open nothing in the editor; if Godot's import rewrites any `.tres` file, include that in the commit.

- [ ] **Step 6: Run all tests, lint, commit**

Some existing tests may assume 3 specials per real species (grep `specials.size()` and `get_slot_count`
in `tests/`). Fix only assumptions about the shipped data, and report each one.

```bash
git add data/abilities data/species tests/unit/data/test_game_data.gd
git commit -m "feat: add the 18 Cycle 2 abilities, pools of 6 and loadouts of 4"
```

---

### Task 2: R slot and a heal-heavy battle

**Files:**
- Test: `tests/ui/test_ability_bar.gd`, `tests/ui/test_player_commander.gd`, `tests/battle/test_ai_battle_smoke.gd`

These tests cover behaviour that already exists (R key, fourth bar slot) or that the earlier items
guarantee (heal decay). They may pass at once; then prove each one can fail: temporarily break the
production code (e.g. shorten `ABILITY_ACTIONS` to three entries, set `heal_decay` to 1.0 in
`data/combat_config.tres` for the smoke test — or, if that is too slow, report what you tried), run,
see it fail, and restore it (`git diff` must be clean for production files).

- [ ] **Step 1: Ability bar shows the fourth special**

Append to `tests/ui/test_ability_bar.gd`:

```gdscript
func test_fourth_special_gets_the_r_slot() -> void:
	var specials := _actor.state.species.specials
	specials.append(Fx.ability(&"four"))
	_bar.show_beast(_actor)
	assert_eq(_bar.get_slot_count(), 5)
	assert_eq(_bar.get_slot_name(3), "Four")
	assert_eq(_bar.get_slot_name(4), "Dodge")
```

- [ ] **Step 2: The R key orders the fourth special**

Append to `tests/ui/test_player_commander.gd`:

```gdscript
func test_r_key_uses_the_fourth_special() -> void:
	var species := _blue[0].state.species
	var strike: AbilityData = species.specials[0]
	var fillers: Array = []
	for i in 3:
		fillers.append(Fx.ability(StringName("filler_%d" % i), [DamageType.Type.FIRE], 10.0, 5.0))
	species.specials.assign(fillers + [strike])
	_blue[0].state.current_target = _red[0].state
	await wait_process_frames(2)
	_press("ability_4")
	await wait_physics_frames(3)
	assert_true(_damaged(_red[0]), "R casts the long strike in slot 4")
```

- [ ] **Step 3: A heal-heavy AI battle still ends**

Append to `tests/battle/test_ai_battle_smoke.gd`:

```gdscript
## Spec §5/§9: heals fade (heal_decay), so even two teams that all heal reach a result.
func test_heal_heavy_ai_battle_still_ends() -> void:
	var trainer: TrainerProfile = load("res://data/trainers/normal.tres")
	var blue := TeamSetup.new()
	blue.members.assign([_healer(&"felsbrecher"), _healer(&"dornranke")])
	blue.trainer = trainer
	var red := TeamSetup.new()
	red.members.assign([_healer(&"glutschwinge"), _healer(&"funkenwerk")])
	red.trainer = trainer
	var setup := BattleSetup.new()
	setup.teams.assign([blue, red])
	var scene: Node = SCENE.instantiate()
	scene.setup = setup
	add_child_autofree(scene)
	await wait_physics_frames(1)
	var manager: BattleManager = scene.find_children("*", "BattleManager", true, false)[0]
	await wait_until(
		func() -> bool: return manager.get_phase() == BattleManager.Phase.OVER, TIMEOUT
	)
	assert_eq(manager.get_phase(), BattleManager.Phase.OVER)
	gut.p("Heal-heavy: winner %d after %.1f s" % [manager.get_winner(), manager.get_fight_time()])


## A member of [param species_id] whose loadout is its heal plus its first three specials.
func _healer(species_id: StringName) -> TeamMember:
	var species: BeastSpeciesData = load("res://data/species/%s.tres" % species_id)
	var heal: AbilityData = null
	for ability in species.ability_pool:
		if ability.effect == AbilityData.Effect.HEAL:
			heal = ability
	var loadout: Array = [heal]
	loadout.append_array(species.specials.slice(0, 3))
	return TeamMember.of(species, loadout)
```

(Check how `TeamSetup` exposes its members and trainer — `core/battle/team_setup.gd` — and adapt the
two constructions if the names differ; keep the behaviour.)

- [ ] **Step 4: Run the three scripts**

Run: `./scripts/test.ps1 -gselect=test_ability_bar`, `-gselect=test_player_commander`,
`-gselect=test_ai_battle_smoke` — all pass; then the break-and-restore checks described above.

- [ ] **Step 5: Run all tests, lint, commit**

```bash
git add tests/ui/test_ability_bar.gd tests/ui/test_player_commander.gd tests/battle/test_ai_battle_smoke.gd
git commit -m "test: cover the R slot and a heal-heavy AI battle"
```

---

### Task 3: Verification, docs, hand-over

- [ ] **Step 1: Full verification**

Run: `./scripts/test.ps1` (all pass), `./scripts/lint.ps1` (clean), `./scripts/balance.ps1 -Runs 3`.
The roster now fights with 4 specials and the new effects: record win rates, average duration and
timeouts (must be 0). Win rates outside 40–60 % are expected and are tuned in item 7.

- [ ] **Step 2: Tick item 4 in TODO.md and commit**

```bash
git add TODO.md
git commit -m "docs: tick new abilities"
```

- [ ] **Step 3: Stop and hand over**

Do not merge. Merge only after the user has tested and says so.
