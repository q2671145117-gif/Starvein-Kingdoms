extends RefCounted
## Right-facing spoon engine. Axle, torsion rope, crank, wheel spokes, banner, and ammunition
## articulate in the space of the original painting. Flight is decorative until the model hits.
const Art := preload("res://resources/visuals/knight_age/machine_catapult.tres")
const C := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const LAUNCH := 0.66
const CONTACT := 24
const CHIPS := [&"chip0", &"chip1", &"chip2"]

static func frame_for(action: StringName, elapsed: float, progress: float, hit: float, end: float, _stride := 0.0) -> int:
	if action == &"attack":
		return C.attack_frame(progress, hit, end, CONTACT, 43)
	return floori(fposmod(elapsed, 1.0) * 36.0)


static func _arm(action: StringName, t: float, p: float, hit: float, end: float) -> float:
	match action:
		&"attack":
			var u := clampf(p / hit, 0, 1)
			if p < hit:
				var level := -12.0 * smoothstep(0.0, 0.34, u) + 64 * smoothstep(0.38, LAUNCH, u)
				return level - 4.0 * sin(PI * clampf((u-LAUNCH)/(1.0-LAUNCH),0,1))
			var r := clampf((p-hit)/(end-hit),0,1)
			return 52.0 * (1.0-smoothstep(0.03,0.85,r)) - 2.0 * sin(PI * smoothstep(0.70,1.0,r))
		&"walk", &"charge": return 1.15 * sin(TAU * t * 2)
		&"hit": return -4.4 * (1.0-smoothstep(0.0,0.23,t))
		&"die": return -11.0 * smoothstep(0.0,0.46,t)
	return 0.0


static func _thrower(degrees: float) -> Transform2D:
	return C.around(Art.joints[&"axle"], deg_to_rad(degrees))


static func shot_origin(profile: Resource) -> Vector2:
	return C.fit(profile, Art.source_size) * (_thrower(52.0) * Art.joints[&"stone"])


static func staff_anchor(profile: Resource, action: StringName, elapsed: float, p: float, hit: float, end: float) -> Vector2:
	var matrix := _thrower(_arm(action, elapsed, p, hit, end))
	return C.fit(profile, Art.source_size) * (matrix * Art.joints[&"stone"])


static func _spokes(canvas: CanvasItem, matrix: Transform2D, hub: Vector2, angle: float, tint: Color) -> void:
	# Rotate in the wheel's own circular plane, then project to its painted oval.
	var axis := Transform2D(0.0, hub).scaled_local(Vector2(38.6,41.8)) * Transform2D(angle,Vector2.ZERO)
	C.plate(canvas, Art.plates[&"spokes"], matrix * axis.translated_local(Vector2(-39.5/38.6,-43.2/41.8)), Vector2(79.0/38.6,87.0/41.8),tint)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName, t: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	var base: Texture2D = Art.plates[&"chassis" if side == 0 else &"chassis_red"]
	if not base or not profile.standee_for(side) or base.get_size() != Art.source_size:
		return false
	var matrix := C.fit(profile, Art.source_size)
	var move := action in [&"walk",&"charge"]
	var travel := t * TAU if move else 0.0
	var thrower := _thrower(_arm(action,t,p,hit,end))
	var upper_end := thrower * Art.joints[&"rope_top"]
	var tension := Vector2(0, sin(travel*2) * 1.5) if move else Vector2.ZERO
	# The tether is behind the wooden framework; the fixed winch covers its lower end.
	C.cable(canvas,Art.plates[&"rope"],matrix,Art.joints[&"winch"]+tension,upper_end,12.0,tint)
	C.plate(canvas,Art.plates[&"lever"],matrix * thrower.translated_local(Vector2(0,47)),Vector2(270,155),tint)
	var load := 1.0
	if action == &"attack":
		load = 1.0 if p < hit * LAUNCH else smoothstep(0.70,0.92,clampf((p-hit)/(end-hit),0,1))
	if load > 0.0:
		var load_tint := tint
		load_tint.a *= load
		var settle := Vector2(0,-12.0*(1.0-load))
		C.plate(canvas,Art.plates[&"loaded_stone"], matrix * thrower.translated_local(Vector2(20,8)+settle),Vector2(132,88),load_tint)
	C.plate(canvas,base,matrix,Art.source_size,tint)
	if move:
		_spokes(canvas,matrix,Art.joints[&"rear_wheel"],travel,tint)
		_spokes(canvas,matrix,Art.joints[&"lead_wheel"],travel,tint)
	# Only the cloth is free to move; mount, pennon spike and axle stay fixed.
	var flutter := sin(t * (TAU if move else 3.0)) * (2.8 if move else 1.8)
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
	for i in n:
		var direction := Vector2(-0.9+i*0.86,-1.0+0.09*i)
		direction.x *= facing
		var drift := direction*(8.0+21.0*t) + Vector2(0,23.0*t*t)
		var size := Vector2(9.0-i*1.5,8.0-i*0.9)
		var tex: Texture2D = Art.plates[CHIPS[i]]
		C.plate(canvas,tex,Transform2D((0.8+i*1.32)*t,end+drift).translated_local(-size*0.5),size,Color(1,1,1,1.0-t))
