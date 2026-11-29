extends Resource
## The two schools keep distinct gestures and event-specific effects.
const Paint := preload("res://scripts/visuals/magic_age/arcane_skin.gd")
const INK := preload("res://resources/visuals/magic_age/arcane_frost_mage.tres")

static func frame_for(action: StringName,elapsed: float,progress: float,hit: float,end: float,_stride: float) -> float:
	return Paint.sample(action,elapsed,progress,hit,end).y

static func draw_actor(canvas: CanvasItem,profile: Resource,_side: int,action: StringName,elapsed: float,progress: float,hit: float,end: float,_stride: float,tint: Color) -> bool:
	return Paint.draw(INK,canvas,profile,action,elapsed,progress,hit,end,tint)

static func weapon_point(profile: Resource,action: StringName,elapsed: float,progress: float,hit: float,end: float) -> Vector2:
	return Paint.muzzle(INK,profile,action,elapsed,progress,hit,end)

static func draw_approach(canvas: CanvasItem,start: Vector2,end: Vector2,windup_fraction: float,quality: int) -> void:
	Paint.approach(INK,canvas,start,end,windup_fraction,quality)

static func draw_impact(canvas: CanvasItem,start: Vector2,end: Vector2,age: float,duration: float,_radius: float,_depth: float,quality: int) -> void:
	Paint.impact(INK,canvas,start,end,age,duration,quality)

## Cold mark on the chilled unit, for exactly its surviving model duration.
static func draw_frost_status(canvas: CanvasItem,center: Vector2,radius: float,seconds_left: float,quality: int) -> void:
	var fade := smoothstep(0,0.32,seconds_left)
	var ankle := center+Vector2(0,radius*0.74)
	Paint.stamp(canvas,INK.glyph,ankle+Vector2(0.43,-0.06)*radius,0.65*radius,-0.18,Color(1,1,1,fade*0.87))
	if quality>0:
		Paint.stamp(canvas,INK.veil,ankle+Vector2(-0.14,0)*radius,1.16*radius,0.08,Color(1,1,1,fade*0.76))
