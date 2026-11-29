extends "res://scripts/visuals/legendary_age/sky_motion.gd"

const DESIGN = preload("res://resources/visuals/legendary_age/sky_dragon_king.tres")


static func frame_for(action: StringName, elapsed: float, p: float, hit: float, end: float, _stride:=0.0) -> int:
	return sample(DESIGN,action,elapsed,p,hit,end)


static func draw_actor(canvas: CanvasItem, profile: Resource, side: int, action: StringName,
		elapsed: float, p: float, hit: float, end: float, _stride: float, tint: Color) -> bool:
	return paint(DESIGN,canvas,profile,side,action,elapsed,p,hit,end,tint)


static func release_anchor(profile: Resource) -> Vector2:
	return anchor(DESIGN,profile,&"attack",CONTACT)


static func weapon_point(profile: Resource,action: StringName,elapsed: float,p: float,hit: float,end: float) -> Vector2:
	return anchor(DESIGN,profile,action,sample(DESIGN,action,elapsed,p,hit,end))


static func draw_named_actor(canvas: CanvasItem,profile: Resource,side: int,skill: StringName,elapsed: float,tint: Color) -> bool:
	return skill==&"breath" and paint(DESIGN,canvas,profile,side,skill,elapsed,0,.28,.6,tint)


static func skill_release_anchor(profile: Resource, skill: StringName) -> Vector2:
	return anchor(DESIGN,profile,&"breath",0) if skill==&"breath" else release_anchor(profile)


## F5 can show a normal attack at the instant a breath is emitted. Use the
## same pose and registered jaw as its visible mesh, including on the red side.
static func breath_mouth(profile: Resource, action: StringName, elapsed: float, progress: float,
		hit: float, end: float) -> Vector2:
	var painted_action := &"breath" if action == &"skill" else action
	return weapon_point(profile, painted_action, elapsed, progress, hit, end)


static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,
		_radius: float,_depth_scale:=1.0,quality:=1) -> void:
	if duration<=0 or age<0 or age>=duration: return
	var t:=age/duration
	var dir:=start.direction_to(end)
	if dir==Vector2.ZERO: dir=Vector2.RIGHT
	var fade:=1.0-smoothstep(.12,.91,t)
	var len:=minf(start.distance_to(end),43.0)
	Stamp.stamp(canvas,BREATH,end-dir*(.48*len),dir,len,Color(1,1,1,.9*fade),10.5)
	Stamp.stamp(canvas,STAR,end+dir*(3*t),dir,16.0+5.0*t,Color(1,1,1,fade))
	if quality>=2: Stamp.stamp(canvas,STAR,end+Vector2(-3,-4)*(1+t),dir,6,Color(1,1,1,.60*fade))


## extent is the actual half-angle, not the number of victims. The caster
## path arrives pre-projected; build a true cone basis before projecting it,
## including when the nearest target is directly above or below the caster.
static func draw_skill_effect(canvas: CanvasItem,skill: StringName,start: Vector2,end: Vector2,extent: float,
		age: float,duration: float,_side: int,quality: int) -> void:
	if skill!=&"breath" or duration<=0 or age<0 or age>=duration: return
	var ray:=end-start
	if ray.length_squared()<.001: return
	const Basin=preload("res://scripts/visuals/battlefield_projection.gd")
	var planar:=ray/Vector2(1,Basin.DEPTH_SCALE)
	var half_angle:=clampf(extent,0.0,PI*.48)
	# A fan inscribed in the circular sector. Its terminal corners can never
	# imply a hit beyond the configured reach. Stamps may taper on the edges.
	var along := ray*cos(half_angle)
	var breadth:=planar.orthogonal()*sin(half_angle)*Vector2(1,Basin.DEPTH_SCALE)
	if along.x<0: breadth=-breadth
	var t:=age/duration
	var weight:=1.0-smoothstep(.22,.97,t)
	# The mouth and first flow stay connected until the breath actually fades.
	# Gold centre advances along the long axis; weaker amethyst side plumes
	# fan towards the two flanks instead of stretching a single texture wide.
	var direction := ray.normalized()
	var tail := start - direction * 1.2
	if quality>0:
		for flank: float in [-1.0,1.0]:
			var edge := along + breadth*flank*.83
			_jet(canvas,tail,start+edge,breadth*.22,Color(.89,.88,1,.62*weight))
	_jet(canvas,tail,start+ray*.94,breadth*.43,Color(1,1,1,weight))
	# The wide plume starts with translucent filigree. A short, painted flame
	# with its bright point inside the parted lips joins it to the mouth.
	var throat_length := minf(ray.length() * .26, 29.0)
	var throat_center := tail + direction * (throat_length * .42)
	Stamp.stamp(canvas,BOLT,throat_center,-direction,throat_length,Color(1,.97,1,weight),5.0)
	Stamp.stamp(canvas,STAR,tail+direction*1.5,direction,6.5,Color(1,1,1,.9*weight))
	if quality>=2:
		for flank: float in [-1.0,1.0]:
			var mark: Vector2=start+along*(.72+.17*t)+breadth*(flank*.47)
			Stamp.stamp(canvas,STAR,mark,ray,10.0+6*t,Color(1,1,1,weight*.68))


static func _jet(canvas: CanvasItem,from: Vector2,to: Vector2,half_width: Vector2,ink: Color) -> void:
	var uv:=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	canvas.draw_primitive(PackedVector2Array([from-half_width,to-half_width,to+half_width,from+half_width]),
			PackedColorArray([ink]),uv,BREATH)
