extends RefCounted
## Recipient contacts come from model selections. Cross-dissolve soft edges
## between separate exposures, retaining the caller's transform (world or body).
const Orrery := preload("res://assets/art/vfx/hero_manifestations/orrery.png")
const Flowers := preload("res://assets/art/vfx/hero_manifestations/magnolia.png")
const Canopy := preload("res://assets/art/vfx/hero_manifestations/star_canopy.png")
const Dragon := preload("res://assets/art/vfx/hero_manifestations/dragon_burst.png")
const Butterfly := preload("res://assets/art/vfx/hero_manifestations/butterfly.png")
const Comet := preload("res://assets/art/vfx/arcane_schools/sidereal_comet.png")
const Galaxy := preload("res://assets/art/vfx/astral_court/galaxy.png")

static func motif(canvas: CanvasItem, tex: Texture2D, pos: Vector2, span: Vector2,
		tilt: float, alpha: float, cell := 0, columns := 1) -> void:
	if alpha < 0.005 or span.x < 0.1:
		return
	var x := Vector2.from_angle(tilt) * span.x
	var y := Vector2.from_angle(tilt).orthogonal() * span.y
	var corner := pos - (x + y) * 0.5
	var inset := 0.5 / tex.get_width()
	var left := float(cell)/columns + inset
	var right := float(cell + 1)/columns - inset
	canvas.draw_primitive(PackedVector2Array([corner, corner+x, corner+x+y, corner+y]),
		PackedColorArray([Color(1,1,1,alpha)]),
		PackedVector2Array([Vector2(left,0),Vector2(right,0),Vector2(right,1),Vector2(left,1)]), tex)

static func exposure(canvas: CanvasItem, tex: Texture2D, pos: Vector2, width: float,
		key: float, roll := 0.0, alpha := 1.0) -> void:
	var phase := clampf(key,0.0,3.0)
	var index := floori(phase)
	var next := smoothstep(0.0,1.0,phase-index)
	motif(canvas,tex,pos,Vector2.ONE*width,roll,alpha*(1.0-next),index,4)
	if next > 0.005:
		motif(canvas,tex,pos,Vector2.ONE*width,roll,alpha*next,index+1,4)

## Paint the resolving impact directly on the target; transport and damage clocks
## stay with the caller. A reflected direction keeps feather/leaf fall upright.
static func ordinary(canvas: CanvasItem, sheet: Texture2D, start: Vector2,
		at: Vector2, age: float, duration: float, width: float) -> void:
	const Contact := preload("res://scripts/visuals/painted_contact.gd")
	var t := age / maxf(0.001,duration)
	var opacity := 1.0 - smoothstep(0.71,1.0,t)
	Contact.draw(canvas, sheet, at, start.direction_to(at), width, t, Vector2(0.5,0.5), width, Color(1,1,1,opacity))

static func storm(canvas: CanvasItem, at: Vector2, radius: float, t: float, quality: int) -> void:
	var fade := 1.0-smoothstep(0.76,1.0,t)
	var turn := smoothstep(0.0,0.86,t)
	exposure(canvas,Orrery,at+Vector2(0,-17.0-10.0*t),
		radius*(1.55+0.44*turn),0.65+2.35*turn,-0.26+turn*0.36,0.91*fade)
	var voices := 3 if quality > 0 else 1
	for i in voices:
		var theta := TAU*i/voices + 2.1*turn
		var orbit := Vector2(cos(theta),sin(theta)*0.43)
		var center := at + orbit*radius*(0.81-0.42*turn) - Vector2(0,30.0-17.0*t)
		motif(canvas,Comet,center,Vector2(38,15),theta+PI/2,0.80*fade)

static func meadow(canvas: CanvasItem, at: Vector2, radius: float, t: float, quality: int) -> void:
	var fade := 1.0-smoothstep(0.65,1.0,t)
	for hand: float in [-1.0,1.0]:
		var growth := smoothstep(0.0,0.72,t)
		var place := at + Vector2(hand*(12.0+0.36*radius*growth),-8.0-16.0*growth)
		exposure(canvas,Flowers,place,57.0,3.0*t,hand*0.27,0.9*fade)
		if quality > 0:
			var arc := Vector2(hand*(19+43.0*t),-22.0-37.0*sin(PI*t))
			motif(canvas,Butterfly,at+arc,Vector2(15.0*(0.76+0.24*cos(t*11)),15),hand*0.34,fade)

static func shield(canvas: CanvasItem, center: Vector2, radius: float,
		remaining: float, quality: int) -> void:
	var intensity := smoothstep(0.0,0.29,remaining)
	var ripple := 0.5+0.5*cos(remaining*2.17)
	exposure(canvas,Canopy,center,2.35*radius,1.0+ripple*0.88,-0.055,0.74*intensity)
	if quality > 0:
		var theta := remaining*1.7
		var point := center + Vector2(cos(theta),sin(theta)*0.66)*radius*0.89
		motif(canvas,Galaxy,point,Vector2(13,6),theta,0.67*intensity)

static func contact(canvas: CanvasItem, key: StringName, source: Vector2, at: Vector2,
		t: float, quality: int) -> void:
	var fade := 1.0-smoothstep(0.64,1.0,t)
	var axis := source.direction_to(at)
	match key:
		&"breath_contact":
			exposure(canvas,Dragon,at+axis*7.0*t,72.0,3.0*t,axis.angle(),fade)
		&"storm_contact":
			motif(canvas,Comet,at+Vector2(0,-8*t),Vector2(34-9*t,15+7*t),-1.0+0.45*t,fade)
			exposure(canvas,Orrery,at,45.0,1.5+1.5*t,-0.4+0.65*t,0.88*fade)
		&"queen_restored":
			exposure(canvas,Flowers,at+Vector2(0,-31.0*smoothstep(0.0,0.7,t)),68.0,0.5+2.5*t,-0.26,fade)
			if quality > 0:
				var rise := Vector2(9.0+21.0*sin(PI*t),-14.0-42.0*t)
				motif(canvas,Butterfly,at+rise,Vector2(13+3*cos(11*t),14),-0.18+0.51*t,fade)
		&"star_arrived":
			# The connecting galaxy is a gift to this actual shield bearer.
			var gift := source.lerp(at,smoothstep(0.0,0.48,t))
			motif(canvas,Galaxy,gift,Vector2(46-12*t,18),axis.angle(),fade)
			exposure(canvas,Canopy,at,69.0,t*1.7,0,0.84*fade)
		&"star_blocked", &"star_departed":
			var burst := key == &"star_blocked"
			exposure(canvas,Canopy,at,72.0+11.0*t,2.0+t,-0.04,fade*(0.94 if burst else 0.66))
