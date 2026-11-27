extends Control
## Shared picture-book silhouettes. The same painter illustrates cards and troops.
## draw_figure expects the caller's canvas origin at the feet, facing right.

const Stats := preload("res://scripts/combat/unit_stats.gd")
const Clip := preload("res://scripts/combat/attack_clip.gd")
const SWORD_KEY_TIMES: Array[float] = [0, 6, 12, 16, 18, 24, 33, 39]
const SWORD_HIT_FRAME := 4
# Wrist position, body lean and blade rotation (degrees) in the right-facing silhouette.
const SWORD_POSES: Array[Vector4] = [
	Vector4(13, -22, 0, 0), Vector4(10, -31, -7, -43),
	Vector4(4, -42, -14, -98), Vector4(14, -40, -2, -37),
	Vector4(20, -28, 13, 58), Vector4(17, -19, 16, 100),
	Vector4(9, -20, 6, 50), Vector4(13, -22, 0, 0),
]
const BLUE := Color("#2478b2")
const BLUE_LIGHT := Color("#81d5eb")
const RED := Color("#b7494c")
const RED_LIGHT := Color("#ffab87")
const INK := Color("#343147")
const BOOT := Color("#554753")
const SKIN := Color("#f2c297")
const GOLD := Color("#e8c178")
const STEEL := Color("#c6d5d3")
const MAGIC := Color("#f5e6a7")

@export_range(0, 1) var side: int = 0:
	set(value):
		side = value
		queue_redraw()

@export_enum("盾骑士", "弓箭手", "魔法师", "剑士", "精灵祭司", "岩石巨怪", "长枪兵", "轻骑兵", "重弩手", "投石车", "皇家骑士长", "神射手", "魔剑士", "冰霜术士", "狮鹫", "火焰精灵", "大魔导师", "精灵女王", "圣殿骑士", "冰霜巨人", "飞龙", "天翼战士", "雷霆巨人", "凤凰", "星辉魔炮", "远古龙王", "星辉女王") var kind: int = 0:
	set(value):
		kind = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var factor := minf(size.x / 68.0, size.y / 68.0)
	if factor <= 0.0:
		return
	var feet := Vector2(size.x * 0.5, size.y * 0.93)
	var facing := 1.0 if side == 0 else -1.0
	draw_set_transform(feet, 0.0, Vector2(facing * factor, factor))
	draw_figure(self, side, kind)


static func team_color(team: int) -> Color:
	return BLUE if team == 0 else RED


static func _shape(canvas: CanvasItem, vertices: PackedVector2Array, fill: Color) -> void:
	canvas.draw_colored_polygon(vertices, fill)
	var outline := vertices.duplicate()
	outline.append(vertices[0])
	canvas.draw_polyline(outline, INK, 1.65, true)


static func _line(canvas: CanvasItem, start: Vector2, end: Vector2, fill: Color, width: float) -> void:
	canvas.draw_line(start, end, INK, width + 2.6, true)
	canvas.draw_line(start, end, fill, width, true)


static func _face(canvas: CanvasItem, body := Transform2D.IDENTITY) -> void:
	canvas.draw_circle(body * Vector2(1, -36), 11, INK, true, -1, true)
	canvas.draw_circle(body * Vector2(1, -36), 9.4, SKIN, true, -1, true)
	canvas.draw_circle(body * Vector2(7, -36), 1.5, INK, true, -1, true)


static func sword_pose_frame(progress: float, hit_ratio: float, end_ratio: float) -> float:
	return Clip.sample_frame(progress, hit_ratio, end_ratio, SWORD_KEY_TIMES, SWORD_HIT_FRAME)


static func _uniform(canvas: CanvasItem, cloth: Color, stride: float, body := Transform2D.IDENTITY) -> void:
	_line(canvas, body * Vector2(-5, -14), Vector2(-7 + stride, -1), BOOT, 5.0)
	_line(canvas, body * Vector2(4, -14), Vector2(7 - stride, -2), BOOT, 5.0)
	_shape(canvas, body * PackedVector2Array([Vector2(-7,-33), Vector2(6,-31), Vector2(10,-12), Vector2(6,-9), Vector2(-12,-10)]), cloth)


static func draw_figure(canvas: CanvasItem, team: int, unit_kind: int, stride: float = 0.0, sword_frame := 0.0) -> void:
	var cloth := team_color(team)
	var trim := BLUE_LIGHT if team == 0 else RED_LIGHT
	match unit_kind:
		Stats.Kind.WYVERN, Stats.Kind.DRAGON_KING:
			_dragon(canvas, cloth, trim, stride, unit_kind == Stats.Kind.DRAGON_KING)
			return
		Stats.Kind.PHOENIX:
			_phoenix(canvas, cloth, stride)
			return
		Stats.Kind.FROST_GIANT, Stats.Kind.THUNDER_GIANT:
			_giant(canvas, cloth, stride, unit_kind == Stats.Kind.THUNDER_GIANT)
			return
		Stats.Kind.STAR_CANNON:
			_star_cannon(canvas, cloth, trim)
			return
	if unit_kind == Stats.Kind.GRIFFIN:
		_griffin(canvas, cloth, trim, stride)
		return
	if unit_kind == Stats.Kind.FIRE_SPIRIT:
		_fire_spirit(canvas, cloth, trim)
		return
	if unit_kind == Stats.Kind.CATAPULT:
		_catapult(canvas, cloth, trim)
		return
	if unit_kind == Stats.Kind.LIGHT_CAVALRY:
		_cavalry(canvas, cloth, trim, stride)
		return
	if unit_kind == Stats.Kind.GOLEM:
		_golem(canvas, cloth, trim, stride)
		return
	if unit_kind == Stats.Kind.SWORDSMAN:
		var frame := clampf(sword_frame, 0, SWORD_POSES.size() - 1)
		var index := floori(frame)
		var pose := SWORD_POSES[index].lerp(SWORD_POSES[mini(index + 1, SWORD_POSES.size() - 1)], frame - index)
		var hips := Vector2(0, -13)
		var body := Transform2D(deg_to_rad(pose.z), Vector2.ZERO)
		body.origin = hips - body * hips
		_uniform(canvas, cloth, stride, body)
		_swordsman(canvas, cloth, trim, body, Vector2(pose.x, pose.y), deg_to_rad(pose.w))
		return
	_uniform(canvas, cloth, stride)
	match unit_kind:
		Stats.Kind.TEMPLAR:
			_knight(canvas, cloth, GOLD)
			_shape(canvas, [Vector2(-21,-34), Vector2(-8,-37), Vector2(0,-32), Vector2(-3,-17),
				Vector2(-13,-9), Vector2(-21,-18)], Color("#fff1bd"))
			canvas.draw_circle(Vector2(-11,-25), 5, GOLD)
			canvas.draw_circle(Vector2(-11,-25), 2.8, cloth)
		Stats.Kind.SKY_WARRIOR:
			_helmet(canvas, cloth)
			_shape(canvas, [Vector2(-8,-44), Vector2(-24,-53), Vector2(-22,-45), Vector2(-18,-44),
				Vector2(-18,-39), Vector2(-10,-38)], Color("#ebf6f5"))
			_line(canvas, Vector2(-4,-15), Vector2(21,-40), GOLD, 3)
			_shape(canvas, [Vector2(15,-38), Vector2(29,-52), Vector2(25,-38), Vector2(18,-34)], trim)
		Stats.Kind.STAR_QUEEN:
			_priest(canvas, cloth, GOLD)
			_shape(canvas, [Vector2(-6,-32), Vector2(5,-30), Vector2(14,-6), Vector2(3,-9),
				Vector2(-14,-5)], Color("#a38bca"))
			_crown(canvas, Vector2(0,-46))
			_line(canvas, Vector2(-8,-26), Vector2(4,-16), cloth, 4)
			_star(canvas, Vector2(20,-47), 9.0, MAGIC)
		Stats.Kind.MAGIC_SWORDSMAN:
			_swordsman(canvas, cloth, trim)
			_shape(canvas, [Vector2(12,-26), Vector2(26,-53), Vector2(31,-56), Vector2(29,-42), Vector2(17,-25)], Color("#b092f1"))
			_line(canvas, Vector2(17,-28), Vector2(26,-45), Color("#e8d7ff"), 1.6)
		Stats.Kind.FROST_MAGE:
			_mage(canvas, cloth, Color("#84e3ef"))
			var ice := Color("#d4f9ff")
			for branch in 3:
				var spoke := Vector2.RIGHT.rotated(branch * PI / 3.0) * 8
				_line(canvas, Vector2(21,-47) - spoke, Vector2(21,-47) + spoke, ice, 1.8)
		Stats.Kind.ARCHMAGE:
			_mage(canvas, Color("#7662b4"), cloth)
			_shape(canvas, [Vector2(-15,-35), Vector2(-7,-30), Vector2(2,-32), Vector2(-6,-23)], GOLD)
			_crown(canvas, Vector2(1,-45))
			canvas.draw_arc(Vector2(21,-48), 9, 0.4, TAU - 0.6, 24, GOLD, 3.2, true)
		Stats.Kind.ELF_QUEEN:
			_priest(canvas, cloth, trim)
			_shape(canvas, [Vector2(-8,-31), Vector2(6,-28), Vector2(13,-7), Vector2(-14,-7)], Color("#93c7a6"))
			_line(canvas, Vector2(-6,-28), Vector2(5,-13), cloth, 4)
			_crown(canvas, Vector2(0,-45))
			for petal in 5:
				canvas.draw_circle(Vector2(21,-48) + Vector2.UP.rotated(TAU * petal / 5) * 5, 3.5, Color("#efb6d1"), true, -1, true)
			canvas.draw_circle(Vector2(21,-48), 3.0, GOLD)
		Stats.Kind.KNIGHT: _knight(canvas, cloth, trim)
		Stats.Kind.ARCHER: _archer(canvas, cloth, trim)
		Stats.Kind.MAGE: _mage(canvas, cloth, trim)
		Stats.Kind.PRIEST: _priest(canvas, cloth, trim)
		Stats.Kind.SPEARMAN:
			_helmet(canvas, trim)
			_line(canvas, Vector2(-11,-10), Vector2(28,-45), BOOT, 3.8)
			_shape(canvas, [Vector2(21,-44), Vector2(33,-51), Vector2(28,-39)], STEEL)
			_line(canvas, Vector2(2,-27), Vector2(11,-29), trim, 5)
		Stats.Kind.CROSSBOWMAN:
			_helmet(canvas, cloth)
			_line(canvas, Vector2(-1,-22), Vector2(28,-28), BOOT, 6)
			_line(canvas, Vector2(14,-37), Vector2(20,-16), STEEL, 3.5)
			canvas.draw_polyline(PackedVector2Array([Vector2(14,-37), Vector2(3,-23), Vector2(20,-16)]), GOLD, 1.6, true)
			_line(canvas, Vector2(4,-25), Vector2(30,-29), trim, 1.8)
		Stats.Kind.CAPTAIN:
			_knight(canvas, cloth, GOLD)
			_crown(canvas, Vector2(0, -48))
			_line(canvas, Vector2(-13,-26), Vector2(-6,-21), GOLD, 3.4)
		Stats.Kind.SHARPSHOOTER:
			_archer(canvas, cloth, GOLD)
			_shape(canvas, [Vector2(-9,-46), Vector2(-16,-59), Vector2(-9,-57), Vector2(-1,-45)], GOLD)
			_line(canvas, Vector2(-7,-17), Vector2(6,-30), GOLD, 3.2)


static func _knight(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	# A broad steel face guard, feather crest and heraldic kite shield.
	_line(canvas, Vector2(12,-20), Vector2(19,-40), STEEL, 4)
	_line(canvas, Vector2(9,-27), Vector2(19,-23), GOLD, 2.5)
	canvas.draw_circle(Vector2(12,-20), 3.5, SKIN)
	_face(canvas)
	_shape(canvas, [Vector2(-11,-36), Vector2(-10,-44), Vector2(-5,-49), Vector2(4,-49), Vector2(10,-45), Vector2(12,-39), Vector2(0,-39), Vector2(-4,-32)], STEEL)
	_shape(canvas, [Vector2(-3,-49), Vector2(-8,-54), Vector2(-16,-55), Vector2(-20,-51), Vector2(-19,-45), Vector2(-13,-49), Vector2(-6,-47)], trim)
	_line(canvas, Vector2(-6,-40), Vector2(11,-40), GOLD, 2)
	_shape(canvas, [Vector2(-15,-31), Vector2(-4,-32), Vector2(0,-28), Vector2(-2,-18), Vector2(-8,-12), Vector2(-16,-19), Vector2(-18,-27)], cloth)
	canvas.draw_polyline(PackedVector2Array([Vector2(-15,-25), Vector2(-9,-21), Vector2(-3,-26)]), trim, 2.5, true)
	canvas.draw_circle(Vector2(-9,-25), 2, GOLD)


static func _archer(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	# The bowstring forms a visible triangle against the curved wooden limb.
	_line(canvas, Vector2(-6,-16), Vector2(-13,-37), BOOT, 5)
	_line(canvas, Vector2(-12,-35), Vector2(-17,-44), GOLD, 1.8)
	_face(canvas)
	_shape(canvas, [Vector2(-13,-31), Vector2(-13,-40), Vector2(-8,-47), Vector2(-15,-49), Vector2(-2,-50), Vector2(12,-43), Vector2(13,-40), Vector2(2,-41), Vector2(-5,-35), Vector2(-6,-29)], cloth)
	canvas.draw_line(Vector2(-2,-43), Vector2(9,-41), trim, 2.2, true)
	_line(canvas, Vector2(-8,-29), Vector2(7,-14), GOLD, 2)
	var bow := PackedVector2Array([Vector2(18,-44), Vector2(23,-39), Vector2(26,-31), Vector2(26,-22), Vector2(22,-13), Vector2(18,-9)])
	canvas.draw_polyline(bow, INK, 5, true)
	canvas.draw_polyline(bow, GOLD, 2.5, true)
	canvas.draw_polyline(PackedVector2Array([bow[0], Vector2(8,-26), bow[-1]]), STEEL, 1, true)
	_line(canvas, Vector2(4,-25), Vector2(23,-25), trim, 3.5)
	canvas.draw_circle(Vector2(23,-26), 2.8, SKIN)


static func _mage(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	# Long split robe, bent hat and a lit four-point crystal.
	_shape(canvas, [Vector2(-7,-31), Vector2(5,-31), Vector2(10,-17), Vector2(15,-6), Vector2(3,-8), Vector2(-3,-5), Vector2(-15,-7)], cloth)
	canvas.draw_line(Vector2(1,-28), Vector2(3,-10), trim, 2.4, true)
	_face(canvas)
	_shape(canvas, [Vector2(-15,-40), Vector2(-8,-44), Vector2(-4,-54), Vector2(-10,-59), Vector2(-1,-57), Vector2(9,-45), Vector2(16,-42), Vector2(11,-39), Vector2(-3,-41)], cloth)
	canvas.draw_line(Vector2(-7,-45), Vector2(9,-43), GOLD, 2.3, true)
	_line(canvas, Vector2(15,-3), Vector2(21,-39), GOLD, 3)
	canvas.draw_circle(Vector2(20,-46), 9, Color(MAGIC, 0.20))
	_shape(canvas, [Vector2(21,-54), Vector2(26,-47), Vector2(20,-38), Vector2(16,-46)], trim)
	canvas.draw_circle(Vector2(21,-46), 2, MAGIC)
	_line(canvas, Vector2(2,-26), Vector2(18,-23), trim, 4)
	canvas.draw_circle(Vector2(18,-23), 2.6, SKIN)


static func _swordsman(canvas: CanvasItem, cloth: Color, trim: Color, body := Transform2D.IDENTITY,
		wrist := Vector2(13, -22), blade_angle := 0.0) -> void:
	_shape(canvas, body * PackedVector2Array([Vector2(-6,-35), Vector2(-15,-35), Vector2(-24,-30), Vector2(-17,-28), Vector2(-21,-23), Vector2(-10,-26)]), trim)
	_face(canvas, body)
	_shape(canvas, body * PackedVector2Array([Vector2(-11,-34), Vector2(-13,-43), Vector2(-5,-51), Vector2(1,-48), Vector2(5,-52), Vector2(12,-44), Vector2(9,-40), Vector2(1,-42), Vector2(-3,-36)]), BOOT)
	_line(canvas, body * Vector2(-9,-42), body * Vector2(10,-42), trim, 2.4)
	_line(canvas, body * Vector2(-6,-30), body * Vector2(5,-14), GOLD, 2.5)
	_line(canvas, body * Vector2(3,-26), wrist + Vector2(1,1), cloth, 6)
	# The blade and guard rotate together about the grip; the feet never leave the model anchor.
	var blade := Transform2D(blade_angle, wrist)
	_shape(canvas, blade * PackedVector2Array([Vector2(-1,-3), Vector2(2,-10), Vector2(17,-28), Vector2(16,-18), Vector2(5,-1)]), STEEL)
	canvas.draw_line(blade * Vector2(3,-6), blade * Vector2(14,-21), Color.WHITE_SMOKE, 1.8, true)
	_line(canvas, blade * Vector2(-3,-6), blade * Vector2(7,0), GOLD, 3)
	canvas.draw_circle(wrist, 3.1, SKIN)


static func _priest(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	const LEAF := Color("#83c997")
	const ROBE := Color("#d8ebc2")
	_shape(canvas, [Vector2(-8,-31), Vector2(6,-31), Vector2(15,-5), Vector2(5,-9), Vector2(-1,-4), Vector2(-14,-6)], ROBE)
	_shape(canvas, [Vector2(-7,-29), Vector2(4,-27), Vector2(-1,-8), Vector2(-7,-10)], cloth)
	_face(canvas)
	_shape(canvas, [Vector2(-4,-33), Vector2(-18,-42), Vector2(-13,-32), Vector2(-6,-30)], SKIN)
	_shape(canvas, [Vector2(-11,-36), Vector2(-10,-45), Vector2(-4,-49), Vector2(5,-49), Vector2(11,-43), Vector2(3,-44), Vector2(-5,-39)], GOLD)
	_shape(canvas, [Vector2(-7,-46), Vector2(-15,-47), Vector2(-18,-55), Vector2(-10,-54), Vector2(-4,-49)], LEAF)
	_shape(canvas, [Vector2(-4,-48), Vector2(-1,-57), Vector2(6,-58), Vector2(5,-52)], LEAF)
	_line(canvas, Vector2(14,-3), Vector2(19,-39), BOOT, 2.8)
	_shape(canvas, [Vector2(18,-37), Vector2(11,-43), Vector2(11,-49), Vector2(17,-46), Vector2(20,-41)], LEAF)
	_shape(canvas, [Vector2(19,-38), Vector2(20,-49), Vector2(27,-54), Vector2(27,-47), Vector2(23,-42)], LEAF)
	canvas.draw_circle(Vector2(19,-45), 3.1, MAGIC)
	_line(canvas, Vector2(2,-26), Vector2(17,-25), trim, 4)
	canvas.draw_circle(Vector2(17,-25), 2.7, SKIN)


static func _golem(canvas: CanvasItem, cloth: Color, trim: Color, stride: float) -> void:
	const STONE := Color("#8d9d9e")
	const FACE := Color("#b4c2b5")
	const MOSS := Color("#a5c585")
	_line(canvas, Vector2(-10,-17), Vector2(-12 + stride * 0.6,-5), STONE, 12)
	_line(canvas, Vector2(10,-17), Vector2(11 - stride * 0.6,-5), STONE, 12)
	_shape(canvas, [Vector2(-21,-36), Vector2(-10,-45), Vector2(12,-44), Vector2(22,-33), Vector2(15,-14), Vector2(1,-10), Vector2(-15,-14)], STONE)
	_shape(canvas, [Vector2(-23,-38), Vector2(-15,-38), Vector2(-13,-28), Vector2(-20,-17), Vector2(-29,-18), Vector2(-30,-27)], FACE)
	_shape(canvas, [Vector2(18,-37), Vector2(25,-36), Vector2(30,-28), Vector2(28,-19), Vector2(20,-16), Vector2(16,-22)], STONE)
	_shape(canvas, [Vector2(-14,-44), Vector2(-13,-54), Vector2(-5,-61), Vector2(9,-60), Vector2(16,-53), Vector2(15,-45), Vector2(7,-40), Vector2(-4,-40)], FACE)
	_shape(canvas, [Vector2(-12,-54), Vector2(-7,-62), Vector2(2,-63), Vector2(3,-59), Vector2(8,-62), Vector2(13,-58), Vector2(3,-55)], MOSS)
	canvas.draw_circle(Vector2(-2,-49), 2.2, INK)
	canvas.draw_circle(Vector2(10,-49), 2.2, INK)
	canvas.draw_arc(Vector2(5,-47), 3, 0.15, PI - 0.15, 8, INK, 1.6, true)
	_shape(canvas, [Vector2(-17,-38), Vector2(-5,-36), Vector2(14,-41), Vector2(16,-35), Vector2(0,-27), Vector2(-9,-29)], cloth)
	_shape(canvas, [Vector2(2,-33), Vector2(7,-28), Vector2(2,-20), Vector2(-3,-27)], trim)

static func _helmet(canvas: CanvasItem, trim: Color) -> void:
	_face(canvas)
	_shape(canvas, [Vector2(-11,-36), Vector2(-10,-45), Vector2(-4,-50), Vector2(4,-50),
		Vector2(11,-45), Vector2(14,-40), Vector2(-3,-39), Vector2(-7,-33)], STEEL)
	_line(canvas, Vector2(-8,-43), Vector2(10,-42), trim, 2.3)


static func _crown(canvas: CanvasItem, at: Vector2) -> void:
	var rim := PackedVector2Array()
	for point: Vector2 in [Vector2(-9,0), Vector2(-11,-11), Vector2(-4,-6), Vector2(0,-13),
			Vector2(4,-6), Vector2(10,-11), Vector2(8,0)]:
		rim.append(at + point)
	_shape(canvas, rim, GOLD)


static func _cavalry(canvas: CanvasItem, cloth: Color, trim: Color, stride: float) -> void:
	for x in [-13, 10]:
		_line(canvas, Vector2(x,-16), Vector2(x + stride * signi(x),-2), BOOT, 4.4)
	_shape(canvas, [Vector2(-25,-24), Vector2(-17,-27), Vector2(7,-25), Vector2(10,-38),
		Vector2(15,-41), Vector2(18,-47), Vector2(20,-41), Vector2(29,-36), Vector2(29,-30),
		Vector2(20,-30), Vector2(17,-17), Vector2(10,-11), Vector2(-14,-12), Vector2(-18,-20),
		Vector2(-25,-13), Vector2(-29,-14)], Color("#c38a60"))
	_shape(canvas, [Vector2(-12,-26), Vector2(5,-26), Vector2(7,-18), Vector2(-8,-16)], cloth)
	_helmet(canvas, trim)
	_line(canvas, Vector2(-2,-28), Vector2(6,-24), cloth, 5)
	_line(canvas, Vector2(6,-25), Vector2(19,-32), GOLD, 1.7)
	canvas.draw_circle(Vector2(23,-36), 1.5, INK)


static func _catapult(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	_shape(canvas, [Vector2(-24,-19), Vector2(21,-19), Vector2(25,-11), Vector2(-25,-11)], BOOT)
	_shape(canvas, [Vector2(-18,-20), Vector2(-1,-45), Vector2(17,-20), Vector2(8,-20),
		Vector2(-1,-33), Vector2(-9,-20)], GOLD)
	_line(canvas, Vector2(-21,-51), Vector2(15,-21), BOOT, 4.5)
	canvas.draw_circle(Vector2(-22,-52), 7.4, INK)
	canvas.draw_circle(Vector2(-22,-52), 5.8, STEEL)
	canvas.draw_arc(Vector2(-22,-52), 8.5, 0, PI, 12, GOLD, 3, true)
	_shape(canvas, [Vector2(-5,-31), Vector2(5,-31), Vector2(5,-20), Vector2(-5,-17)], cloth)
	for x in [-16, 15]:
		canvas.draw_circle(Vector2(x,-9), 8.5, INK)
		canvas.draw_circle(Vector2(x,-9), 6.5, GOLD)
		canvas.draw_circle(Vector2(x,-9), 2.7, trim)


static func _griffin(canvas: CanvasItem, cloth: Color, trim: Color, beat: float) -> void:
	var wing := Vector2(-20, -48 - beat * 2.5)
	_shape(canvas, [Vector2(-19,-19), Vector2(-28,-30), Vector2(-27,-17), Vector2(-14,-9),
		Vector2(9,-8), Vector2(20,-20), Vector2(12,-33), Vector2(0,-28)], Color("#c99a65"))
	_shape(canvas, [Vector2(3,-19), wing + Vector2(-8,-5), wing + Vector2(-6,8),
		wing + Vector2(-1,6), wing + Vector2(1,15), wing + Vector2(6,12), Vector2(-9,-16)], Color("#f7e6bf"))
	_shape(canvas, [Vector2(3,-25), Vector2(8,-38), Vector2(4,-47), Vector2(14,-43),
		Vector2(20,-44), Vector2(26,-37), Vector2(22,-27), Vector2(12,-22)], Color("#fff1d4"))
	_shape(canvas, [Vector2(21,-36), Vector2(32,-33), Vector2(28,-27), Vector2(24,-31), Vector2(20,-31)], GOLD)
	canvas.draw_circle(Vector2(19,-37), 2.0, INK)
	_line(canvas, Vector2(0,-11), Vector2(7,-5), GOLD, 3)
	_line(canvas, Vector2(9,-13), Vector2(16,-7), GOLD, 3)
	_shape(canvas, [Vector2(2,-28), Vector2(16,-24), Vector2(10,-18), Vector2(1,-21)], cloth)
	canvas.draw_circle(Vector2(8,-23), 2.5, trim)


static func _fire_spirit(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	_shape(canvas, [Vector2(0,-3), Vector2(-13,-9), Vector2(-19,-24), Vector2(-17,-41),
		Vector2(-9,-34), Vector2(-4,-58), Vector2(2,-51), Vector2(8,-61), Vector2(14,-43),
		Vector2(13,-34), Vector2(20,-39), Vector2(20,-22), Vector2(13,-9)], Color("#e67a42"))
	_shape(canvas, [Vector2(0,-9), Vector2(-10,-19), Vector2(-6,-36), Vector2(0,-31),
		Vector2(6,-45), Vector2(12,-25), Vector2(9,-13)], Color("#ffdf87"))
	canvas.draw_circle(Vector2(-4,-26), 2, INK)
	canvas.draw_circle(Vector2(7,-26), 2, INK)
	_shape(canvas, [Vector2(-13,-18), Vector2(11,-16), Vector2(9,-10), Vector2(-11,-12)], cloth)
	canvas.draw_circle(Vector2(3,-14), 2, trim)


static func _star(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	var rays := PackedVector2Array()
	for i in 8:
		var length := radius if i % 2 == 0 else radius * 0.36
		rays.append(center + Vector2.UP.rotated(i * TAU / 8.0) * length)
	_shape(canvas, rays, color)


static func _dragon(canvas: CanvasItem, cloth: Color, trim: Color, beat: float, royal: bool) -> void:
	var hide := Color("#a69ac9") if royal else Color("#93bd9b")
	var wing := Color("#d8bd83") if royal else Color("#b8d9a8")
	var wingtip := Vector2(-17, -48 - 2 * beat)
	# Common silhouette has a curving tail and a ridged snout; the king also has a mane and crown.
	_shape(canvas, [Vector2(-30,-28), Vector2(-24,-16), Vector2(-13,-10), Vector2(1,-9),
		Vector2(9,-15), Vector2(16,-24), Vector2(10,-34), Vector2(0,-29),
		Vector2(-10,-21), Vector2(-19,-20)], hide)
	_shape(canvas, [Vector2(4,-24), wingtip, wingtip + Vector2(-10,0), Vector2(-26,-28),
		Vector2(-17,-30), Vector2(-13,-21), Vector2(-5,-25), Vector2(-3,-17)], wing)
	_line(canvas, wingtip, Vector2(-12,-24), hide, 2.0)
	_shape(canvas, [Vector2(1,-27), Vector2(4,-40), Vector2(2,-49), Vector2(11,-43),
		Vector2(18,-42), Vector2(21,-36), Vector2(30,-31), Vector2(28,-26),
		Vector2(12,-27), Vector2(6,-21)], hide)
	canvas.draw_circle(Vector2(16,-37), 2.0, INK)
	canvas.draw_circle(Vector2(26,-31), 1.2, INK)
	_line(canvas, Vector2(0,-12), Vector2(7,-5), GOLD, 3)
	_shape(canvas, [Vector2(1,-29), Vector2(13,-26), Vector2(10,-21), Vector2(2,-22)], cloth)
	if royal:
		_crown(canvas, Vector2(12,-40))
		_star(canvas, Vector2(3,-24), 5, trim)
	else:
		_shape(canvas, [Vector2(-12,-16), Vector2(-24,-12), Vector2(-14,-11)], trim)


static func _phoenix(canvas: CanvasItem, cloth: Color, beat: float) -> void:
	var ember := Color("#df7756")
	var gold := Color("#ffd783")
	var tip := Vector2(-21,-43 - 2 * beat)
	_shape(canvas, [Vector2(-1,-22), Vector2(-19,-19), Vector2(-32,-7), Vector2(-19,-11),
		Vector2(-23,-1), Vector2(-8,-10), Vector2(-11,-2), Vector2(2,-13)], ember)
	_shape(canvas, [Vector2(-10,-18), Vector2(0,-31), Vector2(9,-43), Vector2(12,-53),
		Vector2(15,-45), Vector2(21,-48), Vector2(18,-40), Vector2(23,-33),
		Vector2(18,-25), Vector2(5,-13)], gold)
	_shape(canvas, [Vector2(6,-18), tip + Vector2(-7,-7), tip + Vector2(-7,3),
		tip + Vector2(-1,3), tip + Vector2(1,12), Vector2(-11,-23),
		Vector2(-12,-17), Vector2(-3,-19)], ember)
	_shape(canvas, [Vector2(2,-21), Vector2(-16,-37-beat), Vector2(-10,-26)], gold)
	_shape(canvas, [Vector2(19,-36), Vector2(29,-33), Vector2(20,-31)], GOLD)
	canvas.draw_circle(Vector2(16,-37), 1.8, INK)
	_line(canvas, Vector2(8,-27), Vector2(17,-24), cloth, 4.0)


static func _giant(canvas: CanvasItem, cloth: Color, stride: float, thunder: bool) -> void:
	var skin := Color("#9fa4ba") if thunder else Color("#a6d9e4")
	var plate := Color("#817ba3") if thunder else Color("#d5f1f4")
	for x in [-10, 9]:
		_line(canvas, Vector2(x,-20), Vector2(x + signi(x) * stride,-4), skin, 9)
	_shape(canvas, [Vector2(-21,-34), Vector2(-12,-41), Vector2(7,-39), Vector2(20,-34),
		Vector2(17,-19), Vector2(8,-13), Vector2(-11,-14), Vector2(-18,-20)], skin)
	_shape(canvas, [Vector2(-11,-45), Vector2(-7,-56), Vector2(5,-57), Vector2(13,-48),
		Vector2(11,-39), Vector2(4,-35), Vector2(-5,-38)], skin)
	canvas.draw_circle(Vector2(6,-46), 2.0, INK)
	_shape(canvas, [Vector2(-20,-38), Vector2(-11,-40), Vector2(5,-35), Vector2(16,-37),
		Vector2(9,-28), Vector2(-7,-29)], cloth)
	if thunder:
		_shape(canvas, [Vector2(1,-50), Vector2(-5,-55), Vector2(-10,-53), Vector2(-10,-58),
			Vector2(-1,-63), Vector2(8,-58), Vector2(14,-51), Vector2(7,-52)], plate)
		_shape(canvas, [Vector2(20,-45), Vector2(30,-49), Vector2(24,-37), Vector2(29,-39),
			Vector2(16,-20), Vector2(20,-34), Vector2(14,-31)], MAGIC)
	else:
		_shape(canvas, [Vector2(-13,-49), Vector2(-18,-61), Vector2(-10,-56), Vector2(-8,-63),
			Vector2(-2,-57), Vector2(2,-65), Vector2(8,-56), Vector2(14,-60), Vector2(11,-49)], plate)
		_shape(canvas, [Vector2(4,-40), Vector2(14,-39), Vector2(9,-29), Vector2(7,-33),
			Vector2(4,-28), Vector2(-3,-40)], plate)
		_line(canvas, Vector2(-16,-32), Vector2(-20,-17), plate, 7)


static func _star_cannon(canvas: CanvasItem, cloth: Color, trim: Color) -> void:
	_shape(canvas, [Vector2(-22,-23), Vector2(12,-24), Vector2(22,-13), Vector2(-23,-12)], cloth)
	_shape(canvas, [Vector2(-12,-25), Vector2(20,-47), Vector2(29,-39), Vector2(-3,-17)], STEEL)
	_line(canvas, Vector2(13,-43), Vector2(22,-34), GOLD, 4)
	_shape(canvas, [Vector2(19,-46), Vector2(29,-54), Vector2(33,-48), Vector2(29,-40)], trim)
	_star(canvas, Vector2(-3,-26), 7.0, MAGIC)
	for x in [-15, 12]:
		canvas.draw_circle(Vector2(x,-10), 8, INK)
		canvas.draw_circle(Vector2(x,-10), 6.2, GOLD)
		canvas.draw_circle(Vector2(x,-10), 2.5, cloth)
