extends Node
## Autoload "GameSession" (Cycle 2 spec §3.3): what the player picked for the next battle.
## Lives as long as the game runs; nothing is saved to disk.

## The battle scene (BattleScene).
const BATTLE_SCENE := "res://battle/battle_scene.tscn"
## Where "Team select (Esc)" leads.
## TODO(team-select-screen): res://ui/team_select/team_select_screen.tscn once it exists
## (plan Task 10); until then the battle scene simply starts again.
const TEAM_SELECT_SCENE := "res://battle/battle_scene.tscn"

## The battle the team select screen set up; null until the player picked one.
var battle_setup: BattleSetup
## The battle to fight again on restart: the last battle with its random members already
## drawn (BattleSetup.resolved). The battle scene takes it before anything else.
var replay_setup: BattleSetup
## Test seam: when valid, called with the scene path instead of changing the scene.
var scene_changer: Callable


## Leaves the current scene for the team select screen.
func go_to_team_select() -> void:
	replay_setup = null
	_change_scene(TEAM_SELECT_SCENE)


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


func _change_scene(path: String) -> void:
	if scene_changer.is_valid():
		scene_changer.call(path)
	else:
		get_tree().change_scene_to_file(path)
