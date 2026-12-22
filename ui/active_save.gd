class_name ActiveSave
extends RefCounted
## The save a screen works on: the GameSession's, or an unsaved starter collection when the scene
## was started without one, e.g. from the editor.

## Node path of the GameSession autoload (see BattleScene.SESSION_PATH).
const SESSION_PATH := "/root/GameSession"
## Its player team sets the team size of an unsaved starter collection.
const DEFAULT_SETUP := "res://data/battles/default.tres"


## [param screen] must be in the tree. The other parameters: see StarterCollection.create_save.
static func of(
	screen: Node,
	roster: Array[BeastSpeciesData],
	stat_config: StatConfig,
	xp_config: XpConfig,
	genetics: GeneticsConfig,
) -> SaveData:
	var session := screen.get_node_or_null(SESSION_PATH)
	if session != null and session.save_data != null:
		return session.save_data
	var setup := load(DEFAULT_SETUP) as BattleSetup
	var team_size := setup.teams[maxi(setup.get_player_team(), 0)].members.size()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return StarterCollection.create_save(
		roster, team_size, 0, rng, stat_config, xp_config, genetics
	)


## Autosave (Individual beasts spec §6.5) of [param save]; nothing for an unsaved starter
## collection.
static func persist(screen: Node, save: SaveData) -> void:
	var session := screen.get_node_or_null(SESSION_PATH)
	if session != null and session.save_data == save:
		session.save()
