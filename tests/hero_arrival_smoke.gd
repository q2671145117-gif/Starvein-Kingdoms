extends "res://tests/smoke.gd"

const Figures := preload("res://scripts/combat/battle_figures.gd")
const Art := preload("res://scripts/visuals/hero_arrival_art.gd")


func _run() -> void:
	var view := Figures.new()
	root.add_child(view)
	var rules := BattleModel.Rules.new()
	var model := BattleModel.new(rules)
	view.bind(model)
	var seen := {}
	var skills: Array[StringName] = []
	model.skill_performed.connect(func(_unit, action): skills.append(action))
	for kind in model.unit_types.size():
		var stats: BattleModel.Stats = model.unit_types[kind]
		if not stats.is_hero():
			continue
		seen[stats.id] = true
		var sheet: Texture2D = Art.SHEETS.get(stats.id)
		var staged: Figures.HeroStage.Profile = Art.STAGED.get(stats.id)
		if staged:
			_check(staged.timeline.get_track_count() == 6 and staged.duration > Figures.HERO_ARRIVAL_SECONDS,
					"%s has an independent six-channel cinematic timeline" % stats.display_name)
		else:
			_check(sheet != null and sheet.get_width() == 4*sheet.get_height(),
					"%s has four painted phases on one registered entrance sheet" % stats.display_name)
		model.reset()
		view.reset_visuals()
		model.ages.fill(stats.minimum_age)
		_check(not model.summon(0, kind) and view.hero_arrival_unit(0) == null,
				"%s refuses to start an entrance for an unsuccessful purchase" % stats.display_name)
		model.hero_progress.fill(BattleModel.Rules.HERO_PROGRESS_LIMIT)
		_check(model.summon(0, kind) and model.summon(1, kind), "%s normal hero enlistment" % stats.display_name)
		var blue := view.hero_arrival_unit(0)
		var red := view.hero_arrival_unit(1)
		_check(blue == model.units[0] and red == model.units[1], "%s arrivals follow purchased units" % stats.display_name)
		var covers: Array[Texture2D] = [view._hero_arrivals[0].portrait, view._hero_arrivals[1].portrait]
		_check(covers[0] != null and covers[0] == covers[1] and covers[0].resource_path.ends_with("/%s.png" % stats.id),
				"%s reuses its own detailed portrait" % stats.display_name)
		_check(view.hero_arrival_progress(0) == 0.0 and view.hero_arrival_progress(1) == 0.0, "both entrances start independently")
		view.advance_visuals(0.25)
		var progress := view.hero_arrival_progress(0)
		model.paused = true
		view.advance_visuals(2.0)
		_check(view.hero_arrival_progress(0) == progress and view.hero_arrival_progress(1) == progress, "pause freezes both entrances")
		model.paused = false
		blue.hp = 0
		model.unit_removed.emit(blue)
		_check(view.hero_arrival_progress(0) < 0 and view.hero_arrival_progress(1) == progress, "only a fallen entrance clears")
		if not staged:
			_check(not view._manifestations.has(blue) and view._manifestations.has(red),
					"only the live hero retains its independent motif")
		var duration := staged.duration if staged else Figures.HERO_ARRIVAL_SECONDS
		view.advance_visuals(duration - 0.25 + 0.01)
		_check(view.hero_arrival_progress(1) < 0 and red.hp > 0, "living hero stays after entrance timeout")
	_check(seen.size() == 7 and Art.SHEETS.size() + Art.STAGED.size() == seen.size() and skills.is_empty(),
			"the seven hero entrances have dedicated tracks and never emit combat skills")
	model.reset()
	view.reset_visuals()
	_check(view.hero_arrival_unit(0) == null and view.hero_arrival_unit(1) == null, "reset has no prior cues")
	model.hero_progress[0] = BattleModel.Rules.HERO_PROGRESS_LIMIT
	_check(model.summon(0, BattleModel.Stats.Kind.CAPTAIN), "one entrance before settlement")
	model.winner = BattleModel.RED
	_check(view.hero_arrival_unit(0) == null, "winner suppresses the entrance at once")
	view.clear_hero_arrivals()
	_check(view._hero_arrivals[0] == null, "settlement clears the cached event")
	view.free()
	_finish()
