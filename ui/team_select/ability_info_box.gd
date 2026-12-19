class_name AbilityInfoBox
extends PanelContainer
## Hover info for an ability on the team select screen: its values (AbilityInfo.describe)
## and its type multiplier against each slot of the other team.

const HINT := "Hover an ability for details"
const WIDTH := 340
const BACKGROUND := Color(0.06, 0.07, 0.09, 0.9)

var _label: Label


func _init() -> void:
	custom_minimum_size.x = WIDTH
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 14)
	add_child(_label)
	clear()


## [param attacker_types]: the user's creature types; [param opponents]: the TeamMember (or
## null) of every slot of the other team.
func show_ability(
	ability: AbilityData,
	attacker_types: Array,
	opponents: Array,
	chart: TypeChart,
	heal_decay: float,
) -> void:
	var lines: Array[String] = [AbilityInfo.describe(ability, heal_decay), ""]
	for member: TeamMember in opponents:
		lines.append(AbilityInfo.against(ability, attacker_types, member, chart))
	_label.text = "\n".join(lines)


func clear() -> void:
	_label.text = HINT


func get_text() -> String:
	return _label.text
