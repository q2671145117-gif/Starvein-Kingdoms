extends RefCounted

const Contact := preload("res://scripts/visuals/painted_contact.gd")
const ICE := preload("res://assets/art/vfx/elemental_contact/ice.png")
## Event effects shared by the two schools. The sentinel also uses the stamp primitive.
const Rig := preload("res://scripts/visuals/magic_age/arcane_ink.gd")

## Textured quad in current caller coordinates. This also works when the caller
## has already installed a depth-scaled or team-reflected body transform.
static func stamp(canvas: CanvasItem, ink: Texture2D, center: Vector2, width: float, angle: float, tint: Color) -> void:
	if tint.a<=0.003 or width<=0.05: return
	var ux := Vector2.from_angle(angle)*width
	var vy := Vector2(-ux.y,ux.x)*ink.get_height()/ink.get_width()
	var corner := center-(ux+vy)*0.5
	canvas.draw_primitive(PackedVector2Array([corner,corner+ux,corner+ux+vy,corner+vy]),PackedColorArray([tint]),
		PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),ink)

static func approach(r: Rig, canvas: CanvasItem, start: Vector2, end: Vector2, windup: float, quality: int) -> void:
	var cut := 0.58 if r.hero else 0.65
	if windup<=cut: return
	var t := clampf((windup-cut)/(1.0-cut),0,1)
	var ray := end-start
	if ray.length_squared()<1.0: return
	var tip := start.lerp(end,t)
	var width := minf(43.0 if r.hero else 38.0, start.distance_to(tip)+3)
	var axis := ray.normalized()
	stamp(canvas,r.projectile,tip-axis*(width*0.42),width,axis.angle(),Color(1,1,1,0.97))
	if quality>=2 and r.hero and t>0.4:
		stamp(canvas,r.burst,tip-axis*(0.67*width),width*0.21,0.8*t,Color(1,1,1,0.6))

static func impact(r: Rig,canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,quality: int) -> void:
	var t := clampf(age/maxf(0.001,duration),0,1)
	var fade := 1.0-smoothstep(0.13,1,t)
	var dir := start.direction_to(end)
	var width := lerpf(28 if r.hero else 24,60 if r.hero else 52,ease(t,0.42))
	if r.hero:
		stamp(canvas,r.burst,end,width,0.17*t,Color(1,1,1,fade))
	else:
		Contact.draw(canvas, ICE, end, dir, 59.0, t)
	if quality:
		var tex := r.burst if r.hero else r.veil
		var offset := Vector2(-11*t,-5-12*t)
		stamp(canvas,tex,end+offset,width*(0.28 if r.hero else 0.53),-0.4+0.22*t,Color(1,1,1,fade*0.74))
