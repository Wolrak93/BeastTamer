class_name BattleResultPanel
extends PanelContainer
## End-of-battle screen in the middle: "Victory!" / "Defeat" / "Draw", the battle time, the coins
## of a win (Obtaining beasts spec §6.4), the XP of every own beast (Individual beasts spec §7.2)
## and a restart and a team select button; after a won wild battle also "Bind".

signal restart_requested
signal team_select_requested
signal bind_requested

const RESTART_ACTION := "debug_restart"
const TEAM_SELECT_ACTION := "leave_battle"
const BACKGROUND := Color(0.06, 0.07, 0.09, 0.9)
const COLOR_VICTORY := Color(1.0, 0.85, 0.3)
const COLOR_DEFEAT := Color(1.0, 0.35, 0.3)
const COLOR_DRAW := Color(0.8, 0.8, 0.85)
const WIDTH := 360
## Team names by team id (matching BeastActor.TEAM_COLORS) for AI-vs-AI results.
const TEAM_NAMES: Array[String] = ["Blue", "Red"]
const BUTTON_COLOR := Color(0.2, 0.45, 0.85)
const BUTTON_HOVER_COLOR := Color(0.3, 0.55, 0.95)
const XP_BAR_HEIGHT := 10
const LEVEL_UP_COLOR := Color(0.55, 0.9, 0.55)
const COINS_COLOR := Color(1.0, 0.85, 0.3)

var _title: Label
var _detail: Label
var _rewards: VBoxContainer
var _bind: Button
var _restart: Button
var _team_select: Button


func _init() -> void:
	visible = false
	custom_minimum_size.x = WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(10)
	style.set_content_margin_all(24)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	add_child(column)
	_title = _make_label(44)
	column.add_child(_title)
	_detail = _make_label(18)
	column.add_child(_detail)
	_rewards = VBoxContainer.new()
	_rewards.add_theme_constant_override("separation", 6)
	_rewards.visible = false
	column.add_child(_rewards)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	_bind = _make_button("Bind")
	_bind.visible = false
	_bind.pressed.connect(func() -> void: bind_requested.emit())
	buttons.add_child(_bind)
	_restart = _make_button("")
	_restart.pressed.connect(func() -> void: restart_requested.emit())
	buttons.add_child(_restart)
	_team_select = _make_button("")
	_team_select.pressed.connect(func() -> void: team_select_requested.emit())
	buttons.add_child(_team_select)
	_name_buttons("Restart", "Team select")


## Names the buttons after what they do in a wild battle (Obtaining beasts spec §3.3).
func show_wild_buttons() -> void:
	_name_buttons("New encounter", "Wild areas")


## [param winner]: team id or [constant BattleRules.DRAW]. [param player_team] -1 (AI vs AI)
## names the winning team instead of "Victory!" / "Defeat".
func show_result(winner: int, player_team: int, fight_seconds: float) -> void:
	if winner == BattleRules.DRAW:
		_set_title("Draw", COLOR_DRAW)
	elif player_team < 0:
		_set_title("%s wins!" % team_name(winner), COLOR_VICTORY)
	elif winner == player_team:
		_set_title("Victory!", COLOR_VICTORY)
	else:
		_set_title("Defeat", COLOR_DEFEAT)
	_detail.text = "Battle time %s" % format_time(fight_seconds)
	visible = true


## One row per beast of [param beasts] (slot order) with its [param results] entry: "Name  +N XP",
## the XP bar of its current level (XpRules.level_progress) and the level-up line, if any.
## Above them "+N coins" when [param coins] is not 0. Replaces rows shown before.
func show_rewards(
	beasts: Array[BeastInstance],
	results: Array[LevelUpResult],
	xp_config: XpConfig,
	coins: int = 0,
) -> void:
	assert(results.size() == beasts.size(), "One result per beast")
	for child in _rewards.get_children():
		_rewards.remove_child(child)
		child.queue_free()
	if coins > 0:
		var coins_line := _make_line("+%d coins" % coins)
		coins_line.add_theme_color_override("font_color", COINS_COLOR)
		_rewards.add_child(coins_line)
	for index in beasts.size():
		var beast := beasts[index]
		var result := results[index]
		var row := VBoxContainer.new()
		row.add_child(_make_line("%s  +%d XP" % [beast.get_display_name(), result.xp_gained]))
		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.step = 0.0
		bar.show_percentage = false
		bar.custom_minimum_size.y = XP_BAR_HEIGHT
		bar.value = XpRules.level_progress(beast.xp, beast.level, xp_config)
		row.add_child(bar)
		var summary := result.get_summary()
		if summary != "":
			var line := _make_line(summary)
			line.add_theme_color_override("font_color", LEVEL_UP_COLOR)
			row.add_child(line)
		_rewards.add_child(row)
	_rewards.visible = _rewards.get_child_count() > 0


## The text of every reward row, one line per label; "" without rewards.
func get_reward_text() -> String:
	var lines := PackedStringArray()
	for label: Label in _rewards.find_children("*", "Label", true, false):
		lines.append(label.text)
	return "\n".join(lines)


## The XP bars of the reward rows, in row order.
func get_xp_bars() -> Array[ProgressBar]:
	var bars: Array[ProgressBar] = []
	bars.assign(_rewards.find_children("*", "ProgressBar", true, false))
	return bars


func get_title() -> String:
	return _title.text


func get_detail() -> String:
	return _detail.text


## Shows the button "Bind" (Obtaining beasts spec §6.2).
func show_bind_button() -> void:
	_bind.visible = true


func get_bind_button() -> Button:
	return _bind


func get_restart_button() -> Button:
	return _restart


func get_team_select_button() -> Button:
	return _team_select


static func team_name(team: int) -> String:
	return TEAM_NAMES[team] if team >= 0 and team < TEAM_NAMES.size() else "Team %d" % (team + 1)


## 72.6 -> "1:12"
static func format_time(seconds: float) -> String:
	var whole := floori(seconds)
	return "%d:%02d" % [whole / 60, whole % 60]


func _name_buttons(restart: String, leave: String) -> void:
	_restart.text = "%s (%s)" % [restart, AbilityBar.key_text(RESTART_ACTION, "Enter")]
	_team_select.text = "%s (%s)" % [leave, AbilityBar.key_text(TEAM_SELECT_ACTION, "Esc")]


func _set_title(text: String, color: Color) -> void:
	_title.text = text
	_title.add_theme_color_override("font_color", color)


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE  # Enter / Esc work through their own actions
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_stylebox_override("normal", _button_style(BUTTON_COLOR))
	button.add_theme_stylebox_override("hover", _button_style(BUTTON_HOVER_COLOR))
	button.add_theme_stylebox_override("pressed", _button_style(BUTTON_COLOR.darkened(0.2)))
	return button


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _make_label(font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	return label


func _make_line(text: String) -> Label:
	var label := _make_label(16)
	label.text = text
	return label
