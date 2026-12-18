extends Node
## Autoload "GameSession" (Cycle 2 spec §3.3): what the player picked for the next battle.
## Lives as long as the game runs; nothing is saved to disk.

## Where "Team select (Esc)" leads.
## TODO(team-select-screen): res://ui/team_select/team_select_screen.tscn once it exists
## (TODO.md Cycle 2 item 6); until then the battle scene simply starts again.
const TEAM_SELECT_SCENE := "res://battle/battle_scene.tscn"

## The battle the team select screen set up; null until the player picked one.
var battle_setup: BattleSetup
## Test seam: when valid, called with the scene path instead of changing the scene.
var scene_changer: Callable


## Leaves the current scene for the team select screen.
func go_to_team_select() -> void:
	if scene_changer.is_valid():
		scene_changer.call(TEAM_SELECT_SCENE)
	else:
		get_tree().change_scene_to_file(TEAM_SELECT_SCENE)
