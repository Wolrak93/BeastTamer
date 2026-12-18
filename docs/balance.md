# Balance log

How to measure: `./scripts/balance.ps1 -Runs 3`. This plays every 2v2 line-up of the roster against every
line-up that shares no beast with it, from both sides, which makes 90 match-ups per run. Both teams use
the `normal` AI trainer, so there is no player input. With 180 games per beast, the win rates are
accurate to about ±4 percentage points.

Target for Cycle 1: every beast wins 40–60 % of its games, and an average battle lasts long enough to
give orders (about 25 s or more).

## 2026-12-18 — first pass (feature/roster)

### Starting point (roster copied unchanged from the sandbox)

| Beast | Win % | Dmg dealt / battle |
|---|---|---|
| Dornranke | 61.7 | 111 |
| Gezeitenschlund | 58.3 | 116 |
| Felsbrecher | 56.7 | 105 |
| Funkenwerk | 56.7 | 113 |
| Aschmotte | 33.3 | 59 |
| Glutschwinge | 33.3 | 54 |

Average battle: 23 s (min 5.7 s). This is from 1 run, so the noise is about ±6 points.

Diagnosis:
- **Glutschwinge.** Three of its five opponents resist its slashing and fire damage (rock, aquatic and
  insect). Its specials Fire Breath (11 per hit) and Tail Slam (7 per hit) were weak.
- **Aschmotte.** It is both insect and undead, so bludgeoning hits it ×2.25. Felsbrecher and
  Gezeitenschlund both deal bludgeoning damage. Necrotic Dust was rarely used.
- **Felsbrecher.** It is the strongest tank. Rock resists slashing, piercing and fire, and is immune
  to poison.
- **Battles were too short** to leave room for tactical orders.

### Changes

| What | Before → after |
|---|---|
| Max HP of every beast | ×1.4 overall, then tuned per beast (see below) |
| Glutschwinge | HP 110 → 165, attack 12 → 13, defense 10 → 12, basic power 8 → 9 |
| Aschmotte | HP 90 → 150, attack 10 → 11, defense 9 → 10, basic power 6 → 7 |
| Dornranke | HP 90 → 135, basic power 6 → 7 |
| Felsbrecher | HP 160 → 195, defense 15 → 14, basic power 9 → 8 |
| Funkenwerk | HP 85 → 120 |
| Gezeitenschlund | HP 125 → 165 |
| Fire Breath | power 14 → 18, cooldown 10 → 9 |
| Tail Slam | power 10 → 14, cooldown 8 → 7 |
| Flame Blade | cooldown 6 → 5 |
| Acid Bite | power 14 → 16 |
| Dash | power 8 → 12 |
| Necrotic Dust | power 12 → 14, wind-up 0.9 → 0.7 |
| Thorn Volley | power 12 → 14 |
| Spore Cloud | power 12 → 15 |
| Rock Smash | power 18 → 16 |
| Tidal Slam | power 17 → 15 |

### Result (3 runs, 270 battles, no timeouts)

| Beast | Win % | Dmg dealt / battle | Dmg taken / battle |
|---|---|---|---|
| Dornranke | 55.6 | 140 | 102 |
| Gezeitenschlund | 53.3 | 149 | 152 |
| Felsbrecher | 52.8 | 131 | 158 |
| Aschmotte | 48.3 | 117 | 134 |
| Funkenwerk | 46.1 | 140 | 107 |
| Glutschwinge | 43.9 | 123 | 147 |

Average battle: 27.3 s (min 8.5 s, max 87.7 s).

### Open points for the playtest

- **These numbers do not include a player.** A player who commands well (focus fire, dodging,
  timed specials) should beat the `normal` trainer.
- **Poison is rarely useful.** Rock, undead and construct are immune to it, so Spore Cloud only
  deals about 10 per hit. If this feels bad in play, the next step is to look at the type values,
  not the power numbers.
- **Taunt and Root Grip deal no damage**, so these stats do not capture what they are worth.
