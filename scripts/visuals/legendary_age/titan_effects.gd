extends RefCounted
## Four schools of painted material, drawn only at supplied combat sockets.
const C := preload("res://scripts/visuals/knight_age/machine_canvas.gd")
const STAR := preload("res://assets/art/vfx/legendary_titans/star.png")
const SHELTER := preload("res://assets/art/vfx/legendary_titans/shelter.png")
const BLADE := preload("res://assets/art/vfx/legendary_titans/blade_light.png")
const ICE := preload("res://assets/art/vfx/legendary_titans/frost_bloom.png")
const CROWN := preload("res://assets/art/units/frost_giant/titan/crown_ice.png")
const BOLT := preload("res://assets/art/vfx/legendary_titans/lightning.png")
const FORK := preload("res://assets/art/vfx/legendary_titans/fork.png")
const ARC := preload("res://assets/art/units/thunder_giant/titan/arc_chip.png")


static func _stamp(canvas: CanvasItem, tex: Texture2D, matrix: Transform2D, at: Vector2,
		width: float, angle: float, alpha: float, pivot:=Vector2(0.5,0.5))->void:
	var size:=tex.get_size()*(width/tex.get_width())
	var pose:=matrix*Transform2D(angle,at).translated_local(-pivot*size)
	C.plate(canvas,tex,pose,size,Color(1,1,1,clampf(alpha,0,1)))


static func sword_hit(canvas: CanvasItem, a:Vector2,b:Vector2,t:float,quality:int)->void:
	if t<0 or t>=1:return
	var side:=1 if b.x>=a.x else -1
	var mat:=Transform2D(0,b).scaled_local(Vector2(side,1))
	var alpha:=1-smoothstep(0.20,0.86,t)
	_stamp(canvas,STAR,mat,Vector2.ZERO,20+9.0*sin(PI*t),0.16,alpha)
	if quality>0:
		_stamp(canvas,BLADE,mat,Vector2(-4,-3),32+16*t,-0.12+0.4*t,alpha*0.84)


static func barrier_pulse(canvas: CanvasItem,at:Vector2,span:float,t:float,side:int,quality:int)->void:
	if t<0 or t>=1:return
	var matrix:=Transform2D(0,at).scaled_local(Vector2(1 if side==0 else -1,1))
	var a:=1.0-smoothstep(0.05,0.96,t)
	var radius:=clampf(span,24,38)
	_stamp(canvas,SHELTER,matrix,Vector2.ZERO,radius*(1.62+0.44*smoothstep(0,0.8,t)),0,a*0.65,Vector2(0.50,0.55))
	if quality>0:
		_stamp(canvas,STAR,matrix,Vector2(0,-9-5*t),11+6*t,-0.07,a*0.83)


static func barrier_status(canvas:CanvasItem,at:Vector2,radius:float,seconds:float,quality:int)->void:
	if seconds<=0:return
	var a:=smoothstep(0.0,0.28,seconds)
	var pulse:=0.90+0.07*cos(seconds*3.8)
	_stamp(canvas,SHELTER,Transform2D.IDENTITY,at,radius*1.72,0,a*pulse*(0.55 if quality else 0.48))


static func ice_hit(canvas: CanvasItem, a:Vector2,b:Vector2,t:float,quality:int)->void:
	if t<0 or t>=1:return
	var axis:=Transform2D(0,b).scaled_local(Vector2(1 if b.x>=a.x else -1,1))
	var light:=1-smoothstep(0.20,1.0,t)
	_stamp(canvas,ICE,axis,Vector2.ZERO,32+14*smoothstep(0.0,0.56,t),-0.24,light,Vector2(0.5,0.81))
	if quality>0:
		for i in (3 if quality>1 else 2):
			var p:=Vector2(-8+i*7,-2)+Vector2(float(i)-0.9,-1)*9*t+Vector2(0,19*t*t)
			_stamp(canvas,CROWN,axis,p,3.6+i*1.4,(-1+i)*0.47+t*0.34,light)


static func ice_status(canvas:CanvasItem,at:Vector2,radius:float,seconds:float,quality:int)->void:
	if seconds<=0:return
	var a:=smoothstep(0,0.25,seconds)
	_stamp(canvas,ICE,Transform2D.IDENTITY,at+Vector2(0,2),radius*1.31,0,a*0.73,Vector2(0.5,0.88))
	if quality>0:
		_stamp(canvas,CROWN,Transform2D.IDENTITY,at+Vector2(-radius*0.4,-1.5),radius*0.25,-0.65,a*0.9)


## Anchor both ends of the painted white core independently, including short jumps.
static func bolt_matrix(a:Vector2,b:Vector2,fork:=false) -> Transform2D:
	var src:=Vector2(8,169) if fork else Vector2(10,107)
	var dst:=Vector2(311,163) if fork else Vector2(370,106)
	var path:=b-a
	var scale_y:=minf(path.length()/(dst.x-src.x),0.10 if fork else 0.18)
	var vertical:=path.normalized().orthogonal()*scale_y
	var horizontal:Vector2=(path-vertical*(dst.y-src.y))/(dst.x-src.x)
	var matrix:=Transform2D(horizontal,vertical,Vector2.ZERO)
	matrix.origin=a-matrix.basis_xform(src)
	return matrix


static func electricity(canvas: CanvasItem,a:Vector2,b:Vector2,t:float,jump:bool,quality:int)->void:
	if t<0 or t>=1 or a.distance_squared_to(b)<0.01:return
	var fade:=1-smoothstep(0.11,0.95,t)
	var axis:=bolt_matrix(a,b)
	C.plate(canvas,BOLT,axis,BOLT.get_size(),Color(1,1,1,fade))
	if quality>0:
		var v:=a.direction_to(b)
		var pivot:=a.lerp(b,0.48)
		var side:=-1.0 if jump else 1.0
		var secondary:=pivot+v*minf(21,a.distance_to(b)*0.21)+v.orthogonal()*side*minf(9,a.distance_to(b)*0.10)
		C.plate(canvas,FORK,bolt_matrix(pivot,secondary,true),FORK.get_size(),Color(0.87,0.95,1,fade*0.8))
	if not jump or quality>1:
		_stamp(canvas,ARC,Transform2D.IDENTITY,b,12+8*t,t*0.67,fade)


static func thunder_charge(canvas:CanvasItem,at:Vector2,progress:float,quality:int)->void:
	var alpha:=smoothstep(0.05,0.83,progress)
	if alpha<=0:return
	_stamp(canvas,ARC,Transform2D.IDENTITY,at,8+10*alpha,-0.45+progress*0.72,alpha*0.95)
	if quality>0:
		_stamp(canvas,ARC,Transform2D.IDENTITY,at,7+5*alpha,2.85-progress*0.32,alpha*0.68)


static func depart(canvas: CanvasItem,rig:Resource,profile:Resource,phase:float,tint:Color)->void:
	if phase<=0 or phase>=1:return
	var matrix:=C.fit(profile,rig.size)
	var alpha:=smoothstep(0,0.2,phase)*(1-smoothstep(0.66,1,phase))*tint.a
	var ice:bool=rig.id==&"frost_giant"
	var holy:bool=rig.id==&"templar"
	var count:=3 if holy else 5
	for i in count:
		var bias:float=i-float(count-1)*0.5
		var seed:=rig.hip as Vector2
		seed+=Vector2(bias*(48 if holy else 64),-48+(i%3)*15)
		var travel:=Vector2(12*bias*phase,-63*phase)
		var size:=19.0+(i%3)*8.0
		var angle:=bias*0.36+0.4*phase
		var texture:Texture2D=STAR
		if ice:
			texture=CROWN
			travel.y=(-48+5*i)*sin(PI*phase)+68*phase*phase
		elif not holy:
			texture=ARC
			travel.y=-96*phase
			angle+=phase*0.72
		_stamp(canvas,texture,matrix,seed+travel,size,angle,alpha)
