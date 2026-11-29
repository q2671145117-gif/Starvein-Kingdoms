extends Control
## Draws the same actor as the battlefield in an isolated model-viewer coordinate system.

const Unit := preload("res://scripts/combat/unit.gd")
const Animator := preload("res://scripts/visuals/unit_animation.gd")
const Figures := preload("res://scripts/combat/battle_figures.gd")

var profile: Animator.Profile
var kind := 0
var side := 0
var airborne := false
var action: StringName = &"attack"
var elapsed := 0.0
var mounted_stride := -1.0
var progress := 0.0
var hit_ratio := 0.0
var end_ratio := 1.0
var force_vector := false
var body_skill: StringName
var effect: Figures.VisualEffect
var sample_bounds := Rect2()

# Keep the workbench camera outside the painter. Texture artists may set a
# local draw transform for an individual petal, projectile or rune.
class SkillLayer extends Node2D:
	var sample: Figures.VisualEffect

	func _draw() -> void:
		if sample and sample.age < sample.duration:
			Figures.draw_skill_effect(self, sample)

var _skill_layer: SkillLayer


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	_skill_layer = SkillLayer.new()
	add_child(_skill_layer)


func prepare_effect(appearance: Animator.Profile, stats: Unit.Stats, skill: StringName, team: int,
		vectors_only: bool) -> void:
	effect = null
	if skill.is_empty():
		return
	var facing := 1.0 if team == 0 else -1.0
	var origin := Vector2.ZERO
	var target := Vector2.ZERO
	var extent := 0.0
	var margin := Vector2(12, 12)
	var motion := appearance.active_motion() if not vectors_only else null
	var caster := Animator.actor_transform(appearance, Vector2.UP * appearance.hover_lift(0) * appearance.scale_factor,
			facing, 1.0, Animator.skill_action(skill), 0.0, vectors_only, skill)
	match skill:
		&"sword_array":
			target.x = facing * stats.reach * 0.80
			origin = target
			extent = stats.volley_radius
		&"sword_guard", &"barrier":
			extent = 34
			if skill == &"barrier" and motion and motion.has_method(&"draw_barrier_status"):
				origin = caster * appearance.hit_anchor
				target = origin
		&"rebirth":
			extent = 32
			if motion:
				origin = caster * appearance.hit_anchor
				target = origin
		&"blessing", &"ward":
			extent = stats.support_radius
			if skill == &"blessing" and motion and motion.has_method(&"skill_release_anchor"):
				origin = caster * Animator.skill_release_point(appearance, skill)
		&"storm":
			target.x = facing * stats.reach * 0.55
			origin = target
			extent = stats.storm_radius
		&"cleave":
			target.x = facing * stats.reach
			origin = target
			extent = stats.secondary_radius
		&"chain":
			# One real chain segment begins at a struck unit and ends at a neighbour.
			origin.x = facing * stats.reach * 0.5
			target = origin + Vector2(facing * stats.chain_radius * 0.8, -18)
		&"piercing", &"siege":
			target.x = facing * stats.reach
			if not vectors_only and appearance.active_motion():
				var timing := stats.attack_timing
				var local := Animator.weapon_point(appearance, 0.0, timing.hit_ratio, timing.hit_ratio, timing.follow_through_end_ratio)
				origin = caster * local + Figures.IMPACT_HEIGHT
		&"breath":
			target.x = facing * stats.breath_radius
			extent = deg_to_rad(stats.breath_half_angle)
			margin.y += sin(extent) * stats.breath_radius
			if motion and motion.has_method(&"skill_release_anchor"):
				origin = caster * Animator.skill_release_point(appearance, skill) + Figures.IMPACT_HEIGHT
				target += origin
	if extent > 0 and skill != &"breath":
		margin += Vector2(extent, extent if skill == &"sword_array" else extent * 0.55)
	# Base coordinates are local to the visual feet, exactly as for a battle event.
	effect = Figures.make_skill_effect(appearance, skill, team, origin, target, extent, facing, vectors_only, Vector2.ZERO)
	if skill == &"sword_array":
		effect.duration = stats.volley_duration
	var floor_height := Unit.AIR_HEIGHT if stats.layer == Unit.Stats.AIR else 0.0
	floor_height += appearance.hover_height * appearance.scale_factor
	sample_bounds = Rect2(-45, -82, 90, 92 + floor_height)
	sample_bounds = sample_bounds.expand(origin - Figures.IMPACT_HEIGHT)
	sample_bounds = sample_bounds.expand(target - margin - Figures.IMPACT_HEIGHT).expand(target + margin)
	if effect.artwork:
		_include_clip_bounds(effect.artwork, effect.artwork_transform)
	var body := Animator.skill_action(skill)
	var body_clip := Animator.artwork_for(appearance, body, vectors_only, skill)
	if body_clip:
		_include_clip_bounds(body_clip, Animator.actor_transform(appearance, Vector2.ZERO, facing, 1.0, body, 0.0, vectors_only, skill))


func _include_clip_bounds(clip: Animator.Profile.Clip, transform: Transform2D) -> void:
	for index in clip.frames.get_frame_count(clip.animation):
		var dimensions := clip.frames.get_frame_texture(clip.animation, index).get_size()
		sample_bounds = sample_bounds.merge(transform * Rect2(-dimensions * clip.foot_anchor, dimensions))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#dae5df"))
	if not profile or size.y < 1:
		return
	var foot := Vector2(size.x * 0.5, size.y * 0.76)
	var flight_height := Unit.AIR_HEIGHT if airborne else 0.0
	var hover := profile.hover_lift(elapsed) * profile.scale_factor
	var total_lift := flight_height + hover
	var bob_limit := profile.hover_bob if profile.hover_height > 0 else 0.0
	var upper_lift := flight_height + (profile.hover_height + bob_limit) * profile.scale_factor
	var lower_lift := flight_height + maxf(0.0, profile.hover_height - bob_limit) * profile.scale_factor
	var zoom := minf(size.y / (112.0 + upper_lift), 6.8)
	var facing := 1.0 if side == 0 else -1.0
	var static_body := Animator.uses_standee(profile, action, force_vector, body_skill)
	var bounds := sample_bounds
	if static_body:
		var transform := Animator.actor_transform(profile, Vector2.ZERO, facing, 1.0, action, elapsed, force_vector, body_skill)
		var illustration := transform * profile.preview_body_rect()
		if effect:
			bounds = bounds.merge(illustration)
		else:
			# Keep the ground reference fixed, including for an off-centre spear or siege arm.
			var half_width := maxf(absf(illustration.position.x), absf(illustration.end.x))
			zoom = minf(zoom, (size.x * 0.47) / maxf(half_width, 1.0))
			zoom = minf(zoom, foot.y * 0.94 / maxf(upper_lift - illustration.position.y, 1.0))
			zoom = minf(zoom, (size.y - foot.y) * 0.94 / maxf(illustration.end.y - lower_lift, 1.0))
	if effect:
		zoom = minf(6.8, minf(size.x / (bounds.size.x + 24), size.y / (bounds.size.y + 24)))
		foot = size * 0.5 - bounds.get_center() * zoom + Vector2.DOWN * flight_height * zoom
	var swing := 0.0
	if airborne:
		swing = sin(elapsed * 5.0)
	elif action in [&"walk", &"charge"]:
		swing = sin(elapsed * 12.0)
	var stride := mounted_stride if mounted_stride >= 0 else swing * 3.5
	# Fixed ground reference makes it easy to check feet and compare both facings.
	draw_line(Vector2(maxf(0, foot.x - size.x * 0.19), foot.y),
			Vector2(minf(size.x, foot.x + size.x * 0.19), foot.y), Color("#92aba4"), 2.0)
	var lift := 0.0 if static_body else absf(swing) * 2.6
	var visual_foot := foot - Vector2(0.0, zoom * (total_lift + lift))
	draw_set_transform_matrix(Animator.actor_transform(profile, visual_foot, facing, zoom, action, elapsed, force_vector, body_skill))
	Animator.draw_actor(self, profile, kind, side, action, elapsed, progress, hit_ratio, end_ratio, stride, force_vector, body_skill)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_skill_layer.transform = Transform2D(Vector2.RIGHT * zoom, Vector2.DOWN * zoom, foot - Vector2.DOWN * flight_height * zoom)
	_skill_layer.sample = effect
	_skill_layer.queue_redraw()
