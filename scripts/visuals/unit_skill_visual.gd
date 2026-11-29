extends Resource
## Art for one existing battle skill. The simulation never reads this resource.

const Clip := preload("res://scripts/visuals/unit_visual_clip.gd")

enum Anchor { EVENT_ORIGIN, EVENT_TARGET, CASTER, PATH_CENTER }
enum Direction { FIXED, CASTER_FACING, ALONG_PATH }

@export var body_clip: Clip
@export var effect_clip: Clip
@export var anchor := Anchor.EVENT_ORIGIN
@export var direction := Direction.FIXED
## Offset in effect-local logical pixels. The clip's foot_anchor is its texture pivot.
@export var offset := Vector2.ZERO
@export var scale := Vector2.ONE

func effect_transform(caster: Vector2, origin: Vector2, target: Vector2, facing: float,
		caster_scale := Vector2.ONE) -> Transform2D:
	var point: Vector2
	match anchor:
		Anchor.EVENT_TARGET: point = target
		Anchor.CASTER: point = caster
		Anchor.PATH_CENTER: point = origin.lerp(target, 0.5)
		_: point = origin
	var transform := Transform2D.IDENTITY
	if direction == Direction.ALONG_PATH and not origin.is_equal_approx(target):
		transform = transform.rotated_local((target - origin).angle())
	elif direction != Direction.FIXED and facing < 0.0:
		transform = transform.scaled_local(Vector2(-1, 1))
	# Caster offsets are in actor-local pixels. Event and path art stays in world units.
	if anchor == Anchor.CASTER:
		transform = transform.scaled(caster_scale)
	transform.origin = point
	return transform.translated_local(offset).scaled_local(scale)
