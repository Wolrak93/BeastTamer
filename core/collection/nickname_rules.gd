class_name NicknameRules
extends RefCounted
## What a beast's nickname may be (Individual beasts spec §8.4). An empty nickname shows the
## species' display name; duplicates are allowed.

const MAX_LENGTH := 16


## [param text] without surrounding spaces, cut to MAX_LENGTH characters.
static func clean(text: String) -> String:
	return text.strip_edges().left(MAX_LENGTH).strip_edges()
