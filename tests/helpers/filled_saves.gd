extends RefCounted
## Saves for tests that need more beasts than a new game has. Use via:
## const FilledSaves = preload("res://tests/helpers/filled_saves.gd")


## Writes a save with one beast of each of the six test species to [param slot] of the
## GameSession [param session] and opens it. False when the slot holds a file.
static func start_game(session: Node, slot: int) -> bool:
	if session.slots.store.has_save(slot):
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var now := int(Time.get_unix_time_from_system())
	var save := StarterCollection.create_save(
		Roster.load_species(), 2, now, rng, StatConfig.new(), XpConfig.new()
	)
	return session.slots.write(slot, save, now) == OK and session.continue_game(slot)
