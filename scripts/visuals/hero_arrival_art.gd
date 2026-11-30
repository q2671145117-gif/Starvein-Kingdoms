extends RefCounted
## Entrance cues reuse painted motifs from the seven heroes. Each track plays
## around the doorway on the presentation clock and issues no skill events.

const TRACKS := {
	&"captain": [
		{"art": preload("res://assets/art/vfx/swordsman/sword_contact.png"),
			"from": Vector2(-34, -20), "to": Vector2(79, -79), "width": 182.0,
			"angle": -0.14, "time": Vector2(0.0, 0.58)},
		{"art": preload("res://assets/art/units/captain/guard/lily.png"),
			"from": Vector2(3, -34), "to": Vector2(14, -126), "width": 71.0,
			"time": Vector2(0.13, 0.94)},
	],
	&"sharpshooter": [
		{"art": preload("res://assets/art/vfx/knight_bows/goldstream.png"),
			"from": Vector2(-31, -35), "to": Vector2(95, -94), "width": 193.0,
			"angle": -0.24, "time": Vector2(0.0, 0.56)},
		{"art": preload("res://assets/art/vfx/knight_bows/feather_wake.png"),
			"from": Vector2(7, -80), "to": Vector2(76, -139), "width": 139.0,
			"angle": -0.40, "time": Vector2(0.10, 0.92)},
		{"art": preload("res://assets/art/vfx/knight_bows/royal_lily.png"),
			"from": Vector2(20, -46), "to": Vector2(48, -100), "width": 64.0,
			"time": Vector2(0.24, 0.92)},
	],
	&"archmage": [
		{"art": preload("res://assets/art/vfx/arcane_schools/sidereal_tempest.png"),
			"from": Vector2(2, -15), "to": Vector2(8, -65), "width": 189.0,
			"angle": -0.17, "time": Vector2(0.0, 0.86)},
		{"art": preload("res://assets/art/vfx/arcane_schools/sidereal_star.png"),
			"from": Vector2(0, -43), "to": Vector2(12, -144), "width": 118.0,
			"time": Vector2(0.17, 1.0)},
	],
	&"elf_queen": [
		{"art": preload("res://assets/art/vfx/sylvan_grove/leafward.png"),
			"from": Vector2(-29, -26), "to": Vector2(-46, -105), "width": 84.0,
			"angle": -0.16, "time": Vector2(0.0, 0.92)},
		{"art": preload("res://assets/art/vfx/sylvan_grove/germination.png"),
			"from": Vector2(19, -28), "to": Vector2(62, -104), "width": 103.0,
			"time": Vector2(0.06, 0.81)},
		{"art": preload("res://assets/art/vfx/sylvan_grove/restorative_anemone.png"),
			"from": Vector2(3, -46), "to": Vector2(13, -102), "width": 87.0,
			"time": Vector2(0.26, 1.0)},
	],
	&"dragon_king": [
		{"art": preload("res://assets/art/effects/legendary_sky/royal_breath.png"),
			"from": Vector2(-2, -59), "to": Vector2(34, -135), "width": 204.0,
			"angle": -0.38, "time": Vector2(0.0, 0.83)},
		{"art": preload("res://assets/art/effects/legendary_sky/sun_wheel.png"),
			"from": Vector2(2, -82), "to": Vector2(18, -177), "width": 109.0,
			"time": Vector2(0.25, 1.0)},
	],
	&"star_queen": [
		{"art": preload("res://assets/art/vfx/astral_court/corona.png"),
			"from": Vector2(0, -37), "to": Vector2(13, -126), "width": 185.0,
			"time": Vector2(0.06, 0.97)},
		{"art": preload("res://assets/art/vfx/astral_court/galaxy.png"),
			"from": Vector2(7, -22), "to": Vector2(23, -98), "width": 125.0,
			"angle": 0.15, "time": Vector2(0.14, 0.92)},
	],
	&"wuji_sword_immortal": [
		{"art": preload("res://assets/art/units/wuji_sword_immortal/pilot/cloud_seal.png"),
			"from": Vector2(6, -6), "to": Vector2(8, -19), "width": 200.0,
			"time": Vector2(0.0, 0.94)},
		{"art": preload("res://assets/art/units/wuji_sword_immortal/pilot/jade_sword.png"),
			"from": Vector2(-9, -28), "to": Vector2(42, -139), "width": 151.0,
			"angle": -1.03, "time": Vector2(0.09, 0.82)},
		{"art": preload("res://assets/art/units/wuji_sword_immortal/pilot/jade_rune.png"),
			"from": Vector2(17, -67), "to": Vector2(48, -151), "width": 75.0,
			"time": Vector2(0.22, 1.0)},
	],
}


static func draw(canvas: CanvasItem, id: StringName, gate: Vector2, facing: float, progress: float) -> void:
	var mirror := Vector2(facing, 1.0)
	for track: Dictionary in TRACKS.get(id, []):
		var window: Vector2 = track.time
		if progress <= window.x or progress >= window.y:
			continue
		var time := inverse_lerp(window.x, window.y, progress)
		var motion := ease(time, 0.6)
		var alpha := smoothstep(0.0, 0.23, time) * (1.0 - smoothstep(0.53, 1.0, time))
		var texture: Texture2D = track.art
		var source := texture.get_size()
		var size := source * (float(track.width) * lerpf(0.66, 1.0, motion) / source.x)
		var from: Vector2 = track.from
		var shift := from.lerp(track.to, motion)
		var angle := float(track.get("angle", 0.0)) * facing
		canvas.draw_set_transform(gate + shift * mirror, angle, mirror)
		canvas.draw_texture_rect(texture, Rect2(-size * 0.5, size), false, Color(Color.WHITE, alpha))
	canvas.draw_set_transform(Vector2.ZERO)
