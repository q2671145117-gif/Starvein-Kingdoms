extends PanelContainer
## Shows the winning team, or both teams when the castles draw.
signal replay_requested
signal menu_requested

const Sim := preload("res://scripts/combat/simulation.gd")
const Eras := preload("res://scripts/combat/kingdom_eras.gd")
const CommandButton := preload("res://scripts/combat/battle_command.gd")
const INK := Color("#304253")
const TEAM_INK := [Color("#245e86"), Color("#914447")]
const PAPER := [Color("#e9f4fa"), Color("#fff0eb")]
const WINNER_WIDTH := 660.0
const DRAW_WIDTH := 1272.0

class Medal extends Control:
	var ribbon: Color
	var crowned := false

	func _draw() -> void:
		var center := Vector2(size.x * 0.5, 40)
		for sign_x in [-1, 1]:
			var tail := PackedVector2Array([Vector2(3, 16), Vector2(20, 13), Vector2(29, 40), Vector2(16, 35), Vector2(9, 45)])
			for i in tail.size():
				tail[i] = center + tail[i] * Vector2(sign_x, 1)
			draw_colored_polygon(tail, ribbon)
		draw_circle(center, 29, Color("#b4873f"), true, -1, true)
		draw_circle(center, 26, Color("#ffe398"), true, -1, true)
		var emblem := PackedVector2Array()
		if crowned:
			for p in [Vector2(-17, -9), Vector2(-8, -3), Vector2(0, -15), Vector2(8, -3), Vector2(17, -9), Vector2(12, 10), Vector2(-12, 10)]:
				emblem.append(center + p)
		else:
			for i in 10:
				var length := 17.0 if i % 2 == 0 else 8.0
				emblem.append(center + Vector2.UP.rotated(i * PI / 5) * length)
		draw_colored_polygon(emblem, ribbon)


var _cards: Array[PanelContainer] = []
var _medals: Array[Medal] = []
var _team_titles: Array[Label] = []
var _encouragements: Array[Label] = []
var _stats: Array[Label] = []


func _ready() -> void:
	name = "MatchResults"
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 284
	offset_bottom = 284
	add_theme_stylebox_override("panel", _paper(Color("#fff8e8"), Color("#c5a572"), 22))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	var teams := HBoxContainer.new()
	teams.add_theme_constant_override("separation", 16)
	column.add_child(teams)
	for side in 2:
		var card := PanelContainer.new()
		card.name = "BlueResultCard" if side == Sim.BLUE else "RedResultCard"
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _paper(PAPER[side], TEAM_INK[side].lightened(0.5), 13))
		teams.add_child(card)
		_cards.append(card)
		var content := VBoxContainer.new()
		card.add_child(content)
		var header := HBoxContainer.new()
		header.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_child(header)
		var medal := Medal.new()
		medal.custom_minimum_size = Vector2(78, 87)
		medal.mouse_filter = MOUSE_FILTER_IGNORE
		medal.ribbon = TEAM_INK[side]
		header.add_child(medal)
		_medals.append(medal)
		var words := VBoxContainer.new()
		words.size_flags_vertical = SIZE_SHRINK_CENTER
		header.add_child(words)
		_team_titles.append(_label(words, 27, TEAM_INK[side]))
		_encouragements.append(_label(words, 38, INK))
		_stats.append(_label(content, 24, INK))
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 30)
	column.add_child(actions)
	_command(actions, "ResultReplay", "再玩一次", 1).pressed.connect(replay_requested.emit)
	_command(actions, "ResultMenu", "主菜单", 2).pressed.connect(menu_requested.emit)
	hide()


func show_result(model: Sim) -> void:
	if model.winner == -1:
		return
	var draw := model.winner == Sim.DRAW
	for side in 2:
		var won := model.winner == side
		_cards[side].visible = draw or won
		_medals[side].crowned = won
		_stats[side].visible = _cards[side].visible and model.rules.show_teaching_stats
		if not _cards[side].visible:
			continue
		_medals[side].queue_redraw()
		var team := "蓝方王国" if side == Sim.BLUE else "红方王国"
		_team_titles[side].text = team if model.is_human(side) else team + " · 电脑"
		_encouragements[side].text = "一起完成挑战！" if draw else "守护成功！"
		if _stats[side].visible:
			var s := model.teaching_summary(side)
			var army := "召唤伙伴 %d　最高时代 %s" % [s.summoned, Eras.NAMES[s.highest_age]]
			if model.is_human(side):
				var percent := "%d%%" % s.first_percent if s.attempted > 0 else "未答题"
				_stats[side].text = "答题 %d　首答正确 %d　首答正确率 %s\n纠错答对 %d　最终答对 %d\n%s" % [
					s.attempted, s.first_correct, percent, s.corrected, s.finally_correct, army]
			else:
				_stats[side].text = army
	var width := DRAW_WIDTH if draw else WINNER_WIDTH
	offset_left = -width / 2.0
	offset_right = width / 2.0
	offset_bottom = offset_top
	show()


func _label(parent: Container, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _command(parent: Container, node_name: String, caption: String, command: int) -> Button:
	var button := CommandButton.new()
	button.name = node_name
	button.command = command
	button.text = caption
	button.custom_minimum_size = Vector2(234, 76)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 32)
	button.add_theme_stylebox_override("normal", _paper(Color("#fffdf4"), Color("#bdac8c"), 10))
	button.add_theme_stylebox_override("hover", _paper(Color("#fff0c7"), Color("#ae915a"), 10))
	button.add_theme_stylebox_override("pressed", _paper(Color("#eddaa4"), Color("#ae915a"), 10))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		button.add_theme_color_override(state, INK)
	parent.add_child(button)
	return button


func _paper(bg: Color, edge: Color, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = edge
	box.set_corner_radius_all(20)
	box.set_border_width_all(2)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_content_margin(side, margin)
	return box
