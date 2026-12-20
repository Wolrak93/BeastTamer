class_name SlotInfo
extends RefCounted
## What the save select screen shows for one slot (Individual beasts spec §8.2).

enum State { EMPTY, OK, CORRUPT }

## 1..SaveStore.SLOT_COUNT.
var slot := 0
var state := State.EMPTY
## Only for OK slots:
var beast_count := 0
var highest_level := 0
## Unix time of the last save.
var played_at := 0
