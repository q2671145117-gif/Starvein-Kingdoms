extends RefCounted

const Contact := preload("res://scripts/visuals/painted_contact.gd")
const DUST := preload("res://assets/art/vfx/knight_contact/stone.png")
## Right-facing spoon engine. Axle, torsion rope, crank, wheel spokes, banner, and ammunition
## articulate in the space of the original painting. Flight is decorative until the model hits.
const Art := preload("res://resources/visuals/knight_age/machine_catapult.tres")
const C := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const ViewScale := preload("res://resources/visuals/battle_view_scale.tres")
const LAUNCH := 0.66
const CONTACT := 24
const SLING_RELEASE := 52.0
const WHEEL_RADII := Vector2(60.5, 57.0)
const CHIPS := [&"chip0", &"chip1", &"chip2"]

static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float, _stride := 0.0) -> int:
	if action == &"attack":
		return C.attack_frame(progress, hit, end, CONTACT, 43)
	return floori(fposmod(elapsed, 1.0) * 36.0)


static func _arm(action: StringName, t: float, p: float, hit: float, end: float) -> float:
	match action:
		&"attack":
			var u := clampf(p / hit, 0.0, 1.0)
			if p < hit:
				# A slow crank under load, a brief latch hold, then acceleration
				# around the same steel axle. Cup and stone agree at release.
				var crank := -17.0 * smoothstep(0.02, 0.42, u)
				var pull := smoothstep(0.49, LAUNCH, u)
				var rebound := clampf((u - LAUNCH) / (1.0 - LAUNCH), 0.0, 1.0)
				return lerpf(crank, SLING_RELEASE, pull) + 4.0 * sin(PI * rebound)
			var r := clampf((p-hit)/(end-hit), 0.0, 1.0)
			return SLING_RELEASE * (1.0 - smoothstep(0.02, 0.70, r)) - 3.0 * sin(PI * smoothstep(0.62, 0.93, r))
		&"hit": return -4.4 * (1.0-smoothstep(0.0,0.23,t))
		&"die": return -11.0 * smoothstep(0.0,0.46,t)
	return 0.0


static func _thrower(degrees: float) -> Transform2D:
	return C.around(Art.joints[&"axle"], deg_to_rad(degrees))


static func shot_origin(profile: Resource) -> Vector2:
	return C.fit(profile, Art.source_size) * (_thrower(SLING_RELEASE) * Art.joints[&"stone"])


static func staff_anchor(profile: Resource, action: StringName, elapsed: float, p: float, hit: float, end: float) -> Vector2:
	var matrix := _thrower(_arm(action, elapsed, p, hit, end))
	return C.fit(profile, Art.source_size) * (matrix * Art.joints[&"stone"])


static func wheel_angles(profile: Resource, travel: float) -> Vector2:
	var source_pixel: float = C.fit(profile, Art.source_size).x.length() * ViewScale.wide_unit_scale * profile.scale_factor
	return Vector2.ONE * (travel / source_pixel) / WHEEL_RADII


static func _spokes(canvas: CanvasItem, matrix: Transform2D, hub: Vector2, angle: float, plate: Texture2D, tint: Color) -> void:
	# Rotate in the wheel's own circular plane, then project to its painted oval.
	var axis := Transform2D(0.0, hub).scaled_local(Vector2(38.6,41.8)) * Transform2D(angle,Vector2.ZERO)
	C.plate(canvas, plate, matrix * axis.translated_local(Vector2(-39.5/38.6,-43.2/41.8)), Vector2(79.0/38.6,87.0/41.8),tint)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName, t: float, p: float, hit: float, end: float, stride: float, tint: Color) -> bool:
	var base: Texture2D = Art.plates[&"chassis" if side == 0 else &"chassis_red"]
	if not base or not profile.standee_for(side) or base.get_size() != Art.source_size:
		return false
	var matrix := C.fit(profile, Art.source_size)
	var move := action in [&"walk",&"charge"]
	var wheels := wheel_angles(profile, stride)
	var thrower := _thrower(_arm(action,t,p,hit,end))
	var upper_end := thrower * Art.joints[&"rope_top"]
	# The tether is behind the wooden framework; the fixed winch covers its lower end.
	C.cable(canvas, Art.plates[&"rope"], matrix, Art.joints[&"winch"], upper_end, 12.0, tint)
	var reload := 1.0
	if action == &"attack" and p >= hit * LAUNCH:
		reload = smoothstep(0.32, 0.88, (p - hit) / maxf(end - hit, 0.001))
	# The next stone travels out from behind the chassis along the returning
	# lever. The cup occludes its lower facets when it reaches the socket.
	if reload > 0.0 and reload < 1.0:
		var roll := 1.0 - reload
		var center := Vector2(86, 68.5).lerp(Art.joints[&"axle"] + Vector2(7, 18), roll)
		center.y -= 12.0 * sin(PI * reload)
		var stone := Transform2D(roll * 2.8, center).translated_local(Vector2(-62, -60.5))
		C.plate(canvas, Art.plates[&"boulder"], matrix * thrower * stone, Vector2(124, 121), tint)
	C.plate(canvas, Art.plates[&"lever"], matrix * thrower.translated_local(Vector2(0, 47)), Vector2(270, 155), tint)
	if reload >= 1.0:
		C.plate(canvas, Art.plates[&"loaded_stone"], matrix * thrower.translated_local(Vector2(20, 8)), Vector2(132, 88), tint)
	C.plate(canvas,base,matrix,Art.source_size,tint)
	if not is_zero_approx(stride):
		_spokes(canvas, matrix, Art.joints[&"rear_wheel"], wheels.x, Art.plates[&"spokes"], tint)
		_spokes(canvas, matrix, Art.joints[&"lead_wheel"], wheels.y, Art.plates[&"lead_spokes"], tint)
	# Only the cloth is free to move; mount, pennon spike and axle stay fixed.
	var flutter := sin(wheels.x * 1.8) * 2.8 if move else sin(t * 3.0) * 1.8
	if action == &"attack":
		flutter = -3.8*sin(PI*clampf(p/hit,0,1)) + 1.6*sin(PI*clampf((p-hit)/(end-hit),0,1))
	var flag_transform := Transform2D(deg_to_rad(flutter),Art.joints[&"flag"])
	C.plate(canvas,Art.plates[&"banner" if side==0 else &"banner_red"],matrix*flag_transform,Vector2(126,107),tint)
	return true


static func draw_approach(canvas: CanvasItem, start: Vector2, end: Vector2, fraction: float, _quality: int) -> void:
	if fraction < LAUNCH:
		return
	var t := clampf((fraction-LAUNCH)/(1.0-LAUNCH),0,1)
	var arc := minf(76.0,start.distance_to(end)*0.27)
	var at := start.lerp(end,t) - Vector2(0,4.0*arc*t*(1-t))
	var turn := TAU*0.42*t * signf(end.x-start.x)
	var matrix := Transform2D(turn,at).translated_local(Vector2(-11,-10.5))
	C.plate(canvas,Art.plates[&"boulder"],matrix,Vector2(22,21),Color.WHITE)


static func draw_impact(canvas: CanvasItem, start: Vector2, end: Vector2, age: float, duration: float, _radius: float, _depth_scale:=1.0, quality:=1) -> void:
	var t := clampf(age / maxf(0.001,duration),0,1)
	# Three sunlit stone chips from the actual boulder break at the one struck target.
	var n := 3 if quality>0 else 2
	var facing := 1.0 if end.x >= start.x else -1.0
	Contact.draw(canvas, DUST, end, Vector2(facing, 0), 66.0, t, Vector2(0.4375, 0.708333))
	for i in n:
		var direction := Vector2(-0.9+i*0.86,-1.0+0.09*i)
		direction.x *= facing
		var drift := direction*(8.0+21.0*t) + Vector2(0,23.0*t*t)
		var size := Vector2(9.0-i*1.5,8.0-i*0.9)
		var tex: Texture2D = Art.plates[CHIPS[i]]
		C.plate(canvas,tex,Transform2D((0.8+i*1.32)*t,end+drift).translated_local(-size*0.5),size,Color(1,1,1,1.0-t))
