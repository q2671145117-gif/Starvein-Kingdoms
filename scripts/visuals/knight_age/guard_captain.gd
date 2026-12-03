extends RefCounted

const Motion := preload("res://scripts/visuals/knight_age/guard_motion.gd")
const Rig := preload("res://resources/visuals/knight_age/guard_captain.tres")
const Crescent := preload("res://assets/art/vfx/knight_guard/captain_crescent.png")
const RoyalJudgment := preload("res://scripts/visuals/knight_age/royal_judgment_view.gd")
const JUDGMENT_BODY_SECONDS := 0.28
const JUDGMENT_CONTACT := 0.30
const JUDGMENT_FOLLOW := 0.68

static var _judgment_rig := _make_judgment_rig()


static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, finish: float, _stride := 0.0) -> int:
	return Motion.frame_for(action, elapsed, progress, hit, finish)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, progress: float, hit: float, finish: float, _stride: float, tint: Color) -> bool:
	return Motion.render(canvas, Rig, profile, side, action, elapsed, progress, hit, finish, tint)


static func weapon_point(profile: Resource, _action: StringName, _elapsed: float, progress: float,
		hit: float, finish: float) -> Vector2:
	return Motion.weapon_point(Rig,profile,progress,hit,finish)


static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale := 1.0, quality := 1) -> void:
	draw_facing_impact(canvas,start,end,age,duration,_radius,_depth_scale,quality,signf(end.x-start.x))


static func draw_facing_impact(canvas: CanvasItem, _start: Vector2, end: Vector2, age: float,
		duration: float, _radius: float, _depth_scale: float, quality: int, facing: float) -> void:
	if age < 0.0 or duration <= 0.0 or age >= duration:
		return
	var progress := age / duration
	var frame := mini(5,floori(progress*6.0))
	var width := 60.0 if quality > 0 else 49.0
	var forward := -1.0 if facing < 0 else 1.0
	canvas.draw_set_transform(end, forward * 0.55, Vector2(forward,1.0))
	canvas.draw_texture_rect_region(Crescent, Rect2(Vector2(-0.55,-0.52)*width,Vector2.ONE*width),
			Rect2(frame*128,0,128,128),Color.WHITE)
	canvas.draw_set_transform(Vector2.ZERO)


## Judgment poses are sampled only after an accepted simulation release. The
## same rigid sword and shield paint are used, with a separate follow-through.
static func draw_judgment_actor(canvas: CanvasItem, profile: Resource, side: int, age: float, tint: Color) -> bool:
	if age < 0.0 or age >= JUDGMENT_BODY_SECONDS:
		return false
	var progress := _judgment_progress(age)
	if not Motion.render(canvas, _judgment_rig, profile, side, &"attack", age,
			progress, JUDGMENT_CONTACT, JUDGMENT_FOLLOW, tint):
		return false
	var blade := Motion.weapon_segment(_judgment_rig, profile, progress, JUDGMENT_CONTACT, JUDGMENT_FOLLOW)
	RoyalJudgment.draw_blade_charge(canvas, blade[0], blade[1], age, tint)
	return true


static func judgment_tip(profile: Resource, age: float) -> Vector2:
	return Motion.weapon_point(_judgment_rig, profile, _judgment_progress(age), JUDGMENT_CONTACT, JUDGMENT_FOLLOW)


static func draw_judgment_ground(canvas: CanvasItem, caster_foot: Vector2, facing: float, age: float, quality: int) -> void:
	RoyalJudgment.draw_ground(canvas, caster_foot, facing, age, quality)


static func draw_judgment_release(canvas: CanvasItem, sword_tip: Vector2, facing: float, age: float, quality: int) -> void:
	RoyalJudgment.draw_release(canvas, sword_tip, facing, age, quality)


static func draw_judgment_contact(canvas: CanvasItem, contact: Vector2, facing: float, age: float, quality: int) -> void:
	RoyalJudgment.draw_contact(canvas, contact, facing, age, quality)


static func draw_royal_standard(canvas: CanvasItem, foot: Vector2, clock: float, quality: int) -> void:
	RoyalJudgment.draw_standard(canvas, foot, clock, quality)


static func _judgment_progress(age: float) -> float:
	var phase := clampf(age / JUDGMENT_BODY_SECONDS, 0.0, 1.0)
	return lerpf(JUDGMENT_CONTACT, 1.0, smoothstep(0.0, 1.0, phase))


static func _make_judgment_rig() -> Motion.Rig:
	var rig := Rig.duplicate() as Motion.Rig
	rig.id = &"captain_royal_judgment"
	# The exact release starts at key 4. A low rolled shoulder and withdrawn
	# shield distinguish it from the tall overhead ordinary slash.
	rig.guard_poses = [Vector4.ZERO, Vector4(13, -10, -27, -13), Vector4(18, -8, -34, -18),
			Vector4(21, -8, -34, -20), Vector4(19, -2, -30, -21), Vector4(-4, -10, 22, -15),
			Vector4(-9, -7, 14, -5), Vector4.ZERO]
	rig.weight_poses = [Vector4.ZERO, Vector4(-6, 5, -5, -3), Vector4(-11, 7, -8, -8),
			Vector4(5, 13, 1, -14), Vector4(23, 16, 11, -24), Vector4(26, 13, 9, -18),
			Vector4(7, 5, 4, -6), Vector4.ZERO]
	return rig


## A passive royal standard, sampled only on another living ally within the
## authoritative aura radius. Gold paint is isolated from the original tabard.
static func draw_protection(canvas: CanvasItem, at: Vector2, clock: float, side: int, quality := 1) -> void:
	if not Rig.crest:
		return
	var phase := 0.5 + 0.5 * sin(TAU * clock / 2.8)
	var height := 14.0 if quality > 0 else 11.0
	var size := Rig.crest.get_size() * (height / Rig.crest.get_height())
	var direction := -1.0 if side == 0 else 1.0
	var center := at + Vector2(direction * 14, -7 - 1.4 * phase)
	var rect := Rect2(center - size * 0.5, size)
	canvas.draw_set_transform(Vector2.ZERO)
	if quality > 0:
		canvas.draw_texture_rect(Rig.crest, Rect2(rect.position + Vector2(0.6, 0.9),size), false, Color(0.35,0.25,0.20,0.75))
	canvas.draw_texture_rect(Rig.crest, rect, false, Color(1,1,0.93,0.72 + 0.24 * phase))
