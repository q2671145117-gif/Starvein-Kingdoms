extends Control
## A single non-interactive cue for one player. Everything is sampled in match time.
const Sim = preload("res://scripts/combat/simulation.gd")
const Dock = preload("res://scripts/combat/summon_dock.gd")

signal voice_requested(side: int, text: String)

enum Step { ANSWER, CRYSTAL, RECRUIT, MARCH, EVOLVE, DONE }
const CAPTIONS := ["选一个答案", "得到星晶", "用星晶请伙伴", "伙伴自己出发", "经验满了，城堡升级"]
const INK := Color("#263d51")
const GOLD := Color("#f0bd54")
const CRYSTAL := Color("#8652ad")
const TEAM := [Color("#427ca7"), Color("#ae5955")]
const PAPER := [Color("#f0f9fd"), Color("#fff4e9")]

var step := Step.ANSWER
var _model: Sim
var _dock: Dock
var _side: int
var _choices: Array[Control] = []
var _stock: Control
var _xp_bar: Control
var _earned := 0
var _recruited := false
var _elapsed := 0.0
var _spoken := false
var _paper := StyleBoxFlat.new()
var _outline := StyleBoxFlat.new()


func bind(model: Sim, side: int, panel: Control, dock: Dock, xp_bar: Control) -> void:
	_model = model
	_side = side
	_dock = dock
	_xp_bar = xp_bar
	for index in 3:
		_choices.append(panel.get_node("Choice%d" % index))
	_stock = dock.find_child("BlueStock" if side == Sim.BLUE else "RedStock", true, false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper.bg_color = PAPER[side]
	_paper.border_color = TEAM[side].lightened(0.28)
	_paper.set_corner_radius_all(23)
	_paper.set_border_width_all(2)
	_outline.draw_center = false
	_outline.set_corner_radius_all(15)
	_outline.set_border_width_all(3)
	model.recruited.connect(_on_recruited)
	reset()


func reset() -> void:
	_earned = 0
	_recruited = false
	_enter(Step.ANSWER)


func _enter(next: Step) -> void:
	step = next
	_elapsed = 0
	_spoken = false
	accessibility_description = "" if next == Step.DONE else CAPTIONS[next]


func earned(amount: int) -> void:
	if step == Step.ANSWER and amount > 0:
		_earned = amount


func _on_recruited(side: int) -> void:
	if side == _side:
		_recruited = true


func refresh(delta: float) -> void:
	if not _model.rules.guide_enabled or not _model.is_human(_side) or _model.paused or _model.winner != -1 or step == Step.DONE:
		hide()
		return
	# The existing castle warning owns this strip whenever it is needed.
	if _model.reminder_left[_side] > 0:
		hide()
		return
	if step == Step.ANSWER and _earned == 0 and _model.active_questions[_side].is_empty():
		hide()
		return
	_elapsed += delta
	match step:
		Step.ANSWER:
			if _earned > 0:
				_enter(Step.CRYSTAL)
		Step.CRYSTAL:
			if _elapsed >= 2.0:
				_enter(Step.RECRUIT)
		Step.RECRUIT:
			if _recruited and _elapsed >= 2.5 and _model.preparation_left <= 0:
				_enter(Step.MARCH)
		Step.MARCH:
			if _elapsed >= 4.0:
				_enter(Step.EVOLVE if _model.rules.evolution_enabled else Step.DONE)
		Step.EVOLVE:
			if _elapsed >= 4.0:
				_enter(Step.DONE)
	# A child who wants more thinking time can leave the question open indefinitely.
	visible = step != Step.DONE and _elapsed < 8.0
	if visible:
		if not _spoken:
			_spoken = true
			voice_requested.emit(_side, CAPTIONS[step])
		queue_redraw()


func _draw() -> void:
	if not _model or step == Step.DONE:
		return
	var panel := Rect2(380 if _side == Sim.BLUE else size.x - 702, 119, 322, 67)
	var math_cue := step in [Step.ANSWER, Step.CRYSTAL]
	if math_cue:
		panel.position.x += (panel.size.x - 100.0) * 0.5
		panel.size.x = 100.0
	draw_style_box(_paper, panel)
	var center := panel.position + Vector2(49, 33)
	var motion := 0.5 - 0.5 * cos(TAU * _elapsed / 2.4)
	_outline.border_color = GOLD.lerp(Color("#f6d593"), motion)
	match step:
		Step.ANSWER:
			for i in 3:
				var tile := Rect2(center + Vector2(-33 + i * 23, -12), Vector2(19, 22))
				draw_rect(tile, TEAM[_side].lightened(0.76))
				draw_rect(tile, TEAM[_side], false, 2)
				draw_circle(tile.get_center(), 2.5, INK, true, -1, true)
			# Highlight all options equally, including after a new problem appears.
			for choice in _choices:
				_highlight(choice)
		Step.CRYSTAL:
			_gem(center - Vector2(10, motion * 3), 15)
			draw_string(get_theme_default_font(), center + Vector2(7, 8), "+%d" % _earned,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 20, CRYSTAL)
			_highlight(_stock)
		Step.RECRUIT:
			_gem(center + Vector2(-23, 0), 10)
			_arrow(center, 1)
			_guard(center + Vector2(24, 0))
			var target := _model.auto_kind[_side]
			var card := _dock.card_for(_side, target)
			_highlight(card if _model.can_summon(_side, target) and card else _stock)
		Step.MARCH:
			var direction := 1 if _side == Sim.BLUE else -1
			_guard(center + Vector2(direction * (-20 + motion * 16), -2 * motion))
			_arrow(center + Vector2(direction * 20, 0), direction)
			# Two crossed blades depict the automatic fight at the end of the march.
			var meeting := center + Vector2(direction * 35, 0)
			draw_line(meeting + Vector2(-5, 7), meeting + Vector2(5, -7), INK, 3, true)
			draw_line(meeting + Vector2(5, 7), meeting + Vector2(-5, -7), INK, 3, true)
		Step.EVOLVE:
			var height := 17 + 8 * motion
			for i in 3:
				var tower := Rect2(center + Vector2(-23 + 16 * i, 10 - height), Vector2(13, height))
				draw_rect(tower, TEAM[_side])
			draw_rect(Rect2(center + Vector2(-25, 15), Vector2(50, 5)), INK)
			draw_rect(Rect2(center + Vector2(-24, 16), Vector2(48 * minf(_elapsed / 2, 1), 3)), GOLD)
			_highlight(_xp_bar)
	if not math_cue:
		draw_string(get_theme_default_font(), panel.position + Vector2(99, 43), CAPTIONS[step],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 24, INK)


func _highlight(control: Control) -> void:
	if control and control.is_visible_in_tree():
		draw_style_box(_outline, get_global_transform().affine_inverse() * control.get_global_rect().grow(2))


func _arrow(at: Vector2, direction: int) -> void:
	var head := at + Vector2(direction * 8, 0)
	draw_line(at - Vector2(direction * 8, 0), head, INK, 3, true)
	draw_polyline(PackedVector2Array([head + Vector2(-direction * 5, -5), head,
			head + Vector2(-direction * 5, 5)]), INK, 3, true)


func _gem(at: Vector2, radius: float) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2.UP * radius, at + Vector2.RIGHT * radius * 0.75,
			at + Vector2.DOWN * radius, at + Vector2.LEFT * radius * 0.75]), CRYSTAL)
	draw_line(at + Vector2.LEFT * radius * 0.7, at + Vector2.UP * radius * 0.8, Color("#eacdf9"), 2, true)


func _guard(at: Vector2) -> void:
	draw_circle(at + Vector2(0, -8), 6, TEAM[_side], true, -1, true)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-9, -2), at + Vector2(9, -2),
			at + Vector2(7, 7), at + Vector2(0, 13), at + Vector2(-7, 7)]), TEAM[_side])
	draw_line(at + Vector2(-5, 2), at + Vector2(5, 2), PAPER[_side], 2, true)
