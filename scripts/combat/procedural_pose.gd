extends RefCounted
## Visual-only pose curves. X is the gesture phase in the painter (release = 4),
## Y is signed travel and Z is tension. Clip frame counts and timing are independent.
## The values describe weapon/limb displacement, never a unit's battlefield position.

const CURVES := {
	&"shield": [Vector3(0,0,0), Vector3(1.6,-0.45,1), Vector3(3.4,-0.75,0.9), Vector3(4,1,0.35), Vector3(5.1,0.65,0.5), Vector3(7,0,0)],
	&"spear": [Vector3(0,0,0), Vector3(2.8,-1,0.9), Vector3(4,1,1), Vector3(4.5,0.95,0.8), Vector3(7,0,0)],
	&"heavy": [Vector3(0,0,0), Vector3(2.8,-1,1), Vector3(3.5,-0.85,1), Vector3(4,1,0.2), Vector3(5.1,0.8,0), Vector3(7,0,0)],
	&"bow": [Vector3(0,0,0), Vector3(1,0,0.3), Vector3(3,-0.6,1), Vector3(3.9,-0.6,1), Vector3(4,0.7,0), Vector3(7,0,0)],
	&"crossbow": [Vector3(0,0,0), Vector3(2,0.25,0.85), Vector3(3.9,0.25,1), Vector3(4,-1,0), Vector3(5.7,-0.35,0.55), Vector3(7,0,0)],
	&"cavalry": [Vector3(0,0,0), Vector3(2.6,-0.7,0.7), Vector3(4,1,1), Vector3(5,0.85,0.6), Vector3(7,0,0)],
	&"cast": [Vector3(0,0,0), Vector3(3,-0.8,1), Vector3(4,1,0.7), Vector3(5,0.7,0.15), Vector3(7,0,0)],
	&"heal": [Vector3(0,0,0), Vector3(2,-0.55,0.55), Vector3(3.6,-0.7,1), Vector3(4,0.5,1), Vector3(5.4,0.35,0.5), Vector3(7,0,0)],
	&"siege": [Vector3(0,0,0), Vector3(3.4,-0.65,1), Vector3(4,1,0), Vector3(4.6,0.72,0.2), Vector3(5.3,0.85,0.1), Vector3(7,0,0)],
	&"flight": [Vector3(0,0,0), Vector3(2.4,-1,0.75), Vector3(4,1,0.95), Vector3(5,0.5,0.55), Vector3(7,0,0)],
	&"breath": [Vector3(0,0,0), Vector3(2.5,-0.7,0.85), Vector3(3.5,-0.85,1), Vector3(4,1,1), Vector3(5,0.7,0.4), Vector3(7,0,0)],
}

static func sample(template: StringName, phase: float, amplitude: float) -> Vector2:
	var keys: Array = CURVES.get(template, [])
	if keys.is_empty():
		return Vector2.ZERO
	for index in range(1, keys.size()):
		var previous: Vector3 = keys[index - 1]
		var next: Vector3 = keys[index]
		if phase <= next.x:
			var pose := previous.lerp(next, smoothstep(previous.x, next.x, phase))
			return Vector2(pose.y, pose.z) * amplitude
	return Vector2.ZERO


static func pivot(at: Vector2, degrees: float, offset := Vector2.ZERO) -> Transform2D:
	var transform := Transform2D(deg_to_rad(degrees), Vector2.ZERO)
	transform.origin = at + offset - transform * at
	return transform
