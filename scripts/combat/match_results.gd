extends PanelContainer
## Shows the winning team, or both teams when the castles draw.
signal replay_requested
signal menu_requested

const Sim := preload("res://scripts/combat/simulation.gd")
const Eras := preload("res://scripts/combat/kingdom_eras.gd")
const FORMAL_THEME := preload("res://resources/ui/formal.tres")
const CRESTS := [preload("res://starvein-ui/stage5_badges/faction_blue.png"), preload("res://starvein-ui/stage5_badges/faction_red.png")]
const CROWN := preload("res://starvein-ui/stage5_badges/victory_crown.png")
const VICTORY_STYLE := preload("res://starvein-ui/godot_styles/stage5_badges/victory_frame.tres")
const PAPER_STYLE := preload("res://starvein-ui/godot_styles/stage3_controls/panel_popup.tres")
const INK := Color("#304253")
const TEAM_INK := [Color("#245e86"), Color("#914447")]
const WINNER_WIDTH := 776.0
const DRAW_WIDTH := 1272.0

var _crown := TextureRect.new()
var _replay: Button
var _cards: Array[PanelContainer] = []
var _medals: Array[TextureRect] = []
var _team_titles: Array[Label] = []
var _encouragements: Array[Label] = []
var _stats: Array[Label] = []


func _ready() -> void:
	name = "MatchResults"
	theme = FORMAL_THEME
	z_index = 10
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 183
	offset_bottom = 183

	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var paper := MarginContainer.new()
	for edge in ["left", "right"]:
		paper.add_theme_constant_override("margin_" + edge, 13)
	for edge in ["top", "bottom"]:
		paper.add_theme_constant_override("margin_" + edge, 11)
	add_child(paper)
	paper.add_child(_slice(PAPER_STYLE))
	add_child(_slice(VICTORY_STYLE))
	var inset := MarginContainer.new()
	for edge in ["left", "right"]:
		inset.add_theme_constant_override("margin_" + edge, 48)
	inset.add_theme_constant_override("margin_top", 45)
	inset.add_theme_constant_override("margin_bottom", 47)
	add_child(inset)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	inset.add_child(column)
	_crown.texture = CROWN
	_crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_crown.custom_minimum_size.y = 82
	_crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_crown)
	var teams := HBoxContainer.new()
	teams.add_theme_constant_override("separation", 16)
	column.add_child(teams)
	for side in 2:
		var card := PanelContainer.new()
		card.name = "BlueResultCard" if side == Sim.BLUE else "RedResultCard"
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		teams.add_child(card)
		_cards.append(card)
		var content := VBoxContainer.new()
		card.add_child(content)
		var header := HBoxContainer.new()
		header.alignment = BoxContainer.ALIGNMENT_CENTER
		header.add_theme_constant_override("separation", 16)
		content.add_child(header)
		var medal := TextureRect.new()
		medal.custom_minimum_size = Vector2(95, 95)
		medal.mouse_filter = MOUSE_FILTER_IGNORE
		medal.texture = CRESTS[side]
		medal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		medal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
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
	_replay = _command(actions, "ResultReplay", "再玩一次", &"Primary")
	_replay.pressed.connect(replay_requested.emit)
	var menu := _command(actions, "ResultMenu", "主菜单", &"Back")
	menu.pressed.connect(menu_requested.emit)
	for action in [_replay, menu]:
		var other: Button = menu if action == _replay else _replay
		action.focus_next = action.get_path_to(other)
		action.focus_previous = action.get_path_to(other)
		for direction in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
			action.set_focus_neighbor(direction, action.get_path_to(other))
	hide()


func show_result(model: Sim) -> void:
	if model.winner == -1:
		return
	var draw := model.winner == Sim.DRAW
	_crown.visible = not draw
	for side in 2:
		var won := model.winner == side
		_cards[side].visible = draw or won
		_stats[side].visible = _cards[side].visible and model.rules.show_teaching_stats
		if not _cards[side].visible:
			continue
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
	_replay.grab_focus()


func _slice(style: StyleBoxTexture) -> NinePatchRect:
	var ornament := NinePatchRect.new()
	ornament.texture = style.texture
	ornament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		ornament.set_patch_margin(edge, roundi(style.get_texture_margin(edge)))
	return ornament


func _label(parent: Container, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _command(parent: Container, node_name: String, caption: String, variation: StringName) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.theme_type_variation = variation
	button.custom_minimum_size = Vector2(228, 75)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 31)
	parent.add_child(button)
	return button
