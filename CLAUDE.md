# CLAUDE.md — BeastTamer (project-local)

Global rules live in `~/.claude/CLAUDE.md` (workflow, git branching, communication). This file holds project values.

## PROJECT CONTEXT

PROJECT_TYPE:      private
LANGUAGE:          GDScript
FRAMEWORK:         Godot 4 (4.8 stable, Forward+ renderer)
PACKAGE_MANAGER:   none — addons are vendored in `addons/` (GUT 9.7.1)
TEST_FRAMEWORK:    GUT (Godot Unit Test)
STYLE_GUIDE:       official GDScript style guide
LINTER/FORMATTER:  gdtoolkit (gdlint + gdformat)

## GIT

- Private project → remote alias `github-privat`, account Wolrak93,
  `git config user.email "joachimwingerning@gmail.com"` (already set locally).
- GitHub remote: `origin` → `git@github-privat:Wolrak93/BeastTamer.git` (private repo).

## COMMANDS (PowerShell, from project root)

| Task | Command |
|---|---|
| Run all tests (headless) | `./scripts/test.ps1` |
| Run one test script | `./scripts/test.ps1 -gselect=test_type_chart` |
| Lint + format check | `./scripts/lint.ps1` |
| Auto-format | `./scripts/lint.ps1 -Fix` |
| AI-vs-AI balance run (whole roster) | `./scripts/balance.ps1 [-Runs 3] [-Roster species\|starters\|early\|starters-vs-early] [-EarlyLevel 0] [-Loadouts default\|random] [-Level 128] [-LevelGap 12] [-Genomes random\|wild\|bred\|perfect]` |
| Breeding line simulation (no battles) | `./scripts/breeding.ps1 [-Lines 300] [-Generations 12]` |
| Type matrix tally (spread per type) | `./scripts/type_tally.ps1` |
| Open Godot editor | `./scripts/editor.ps1` |

Godot and gdtoolkit are not on PATH; `scripts/tools.ps1` locates them (override via `GODOT_BIN` / `GDTOOLKIT_DIR`).

## ARCHITECTURE RULES

- Design specs: `docs/superpowers/specs/2026-12-17-battle-prototype-design.md` (Cycle 1),
  `docs/superpowers/specs/2026-12-18-team-building-design.md` (Cycle 2),
  `docs/superpowers/specs/2026-12-19-combat-model-v2-design.md` (Cycle 3.1),
  `docs/superpowers/specs/2026-12-20-individual-beasts-design.md` (Cycle 3.2),
  `docs/superpowers/specs/2026-12-22-breeding-design.md` (Cycle 3.3),
  `docs/superpowers/specs/2026-12-22-obtaining-beasts-design.md` (Cycle 3.4),
  `docs/superpowers/specs/2026-12-22-starter-beasts-design.md` (starters) and
  `docs/superpowers/specs/2026-12-24-new-game-design.md` (new game, first area) — read before changing
  game rules.
- `core/` is pure logic: no `Node`, no scene tree, no `Engine`/`Input` access. Only `RefCounted`/`Resource`.
  Everything in `core/` must be unit-tested.
- `battle/` and `ui/` may depend on `core/`, never the other way round.
- Game content (beasts, abilities, creature types, balancing numbers) lives in `data/` as `.tres` Resources —
  no magic numbers for balancing in code.
- Team size is never hard-coded (teams are arrays of N beasts).
- Player and enemy AI issue orders through the same Commander interface.
- Vendored `addons/` are excluded from linting and must not be edited.

## NOTES

- Repo lives in OneDrive: `.godot/` cache is git-ignored; watch for OneDrive sync conflicts in `.git/`.
- Assets: only CC0 / clearly licensed assets; record source + license in `assets/LICENSES.md`.
