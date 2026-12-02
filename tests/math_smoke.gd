extends "res://tests/smoke.gd"
## Real mineral cycles for each answer representation. Classroom and native
## touch layout have dedicated classroom, preschool_touch and collection_ui suites.

const Sim := preload("res://scripts/combat/simulation.gd")
const Bank := preload("res://scripts/math/question_bank.gd")
const Settings := preload("res://scripts/settings/game_settings.gd")
const DT := 1.0 / 60.0
const RETURN_TIME := Sim.OreCollection.RETURN_SECONDS
# Level, form, actual graphic used by each choice.
const CASES := [
	[2, Bank.Form.ADD_RESULT, "number"],
	[1, Bank.Form.COMPARE, "relation"],
	[0, Bank.Form.MATCH_SHAPE, "shape"],
	[1, Bank.Form.PATTERN, "pattern"],
	[0, Bank.Form.NUM_TO_GROUP, "quantity"],
]


func _run() -> void:
	seed(147042)
	_test_equations()
	for spec: Array in CASES:
		_test_two_players(spec)
		_test_computer(spec)
	_test_continuous_solo()
	_test_settings_file()
	_finish()


func _test_equations() -> void:
	# Grade three retains all six legal unknown positions. Solve each displayed
	# equation with all three choices, independently of the bank's answer key.
	var bank := Bank.new()
	var equation := RegEx.new()
	equation.compile("^([0-9]+|[?]) ([+−]) ([0-9]+|[?]) = ([0-9]+|[?])$")
	for form in [Bank.Form.ADD_RESULT, Bank.Form.SUB_RESULT, Bank.Form.ADD_FIRST,
			Bank.Form.ADD_SECOND, Bank.Form.SUB_SECOND, Bank.Form.SUB_FIRST]:
		var slots := {}
		var valid := true
		for sample in 80:
			var q := bank.make_question(2, form)
			var parsed := equation.search(q.visual)
			if parsed == null or q.visual.count("?") != 1:
				valid = false
				break
			var values := [parsed.get_string(1), parsed.get_string(3), parsed.get_string(4)]
			var gap := values.find("?")
			var expected_gap := 2
			if form in [Bank.Form.ADD_FIRST, Bank.Form.SUB_FIRST]:
				expected_gap = 0
			elif form in [Bank.Form.ADD_SECOND, Bank.Form.SUB_SECOND]:
				expected_gap = 1
			var op := parsed.get_string(2)
			var expected_op := "+" if form in [Bank.Form.ADD_RESULT, Bank.Form.ADD_FIRST, Bank.Form.ADD_SECOND] else "−"
			valid = valid and gap == expected_gap and op == expected_op and q.answers.size() == 3
			var solutions: Array[int] = []
			var distinct := {}
			for option: int in q.answers:
				values[gap] = option
				var a := int(values[0])
				var b := int(values[1])
				var result := int(values[2])
				if (a + b if op == "+" else a - b) == result:
					solutions.append(option)
				valid = valid and mini(a, mini(b, result)) >= 0 and maxi(a, maxi(b, result)) <= 10
				distinct[option] = true
			valid = valid and distinct.size() == 3 and solutions == [q.correct]
			slots[q.answers.find(q.correct)] = true
		_check(valid and slots.size() == 3, "grade-three form %d has one bounded solution with varied answer position" % form)


func _rules(spec: Array) -> Sim.Rules:
	var rules := Sim.Rules.new()
	rules.math_level = spec[0]
	rules.question_forms = spec[1]
	rules.preparation_seconds = 120.0
	return rules


func _matches_choices(q: Dictionary, category: String) -> bool:
	if not q.has("answers") or not q.has("choice_graphics") or q.answers.size() != 3 or not q.answers.has(q.correct):
		return false
	var distinct := {}
	for id: int in q.answers:
		var doc: Dictionary = q.choice_graphics[id]
		if doc.tokens.size() != 1:
			return false
		var token: Dictionary = doc.tokens[0]
		match category:
			"number":
				if token.kind != "number" or token.value != id:
					return false
			"relation":
				if token.kind != "symbol" or token.value != {-1: "<", 0: "=", 1: ">"}.get(id):
					return false
			"shape", "pattern":
				if token.kind != "shape" or id < 100 or token.count != 1:
					return false
				if (q.draw.layout == "pattern") != (category == "pattern"):
					return false
			"quantity":
				if token.kind != "shape" or token.count != id:
					return false
		distinct[id] = true
	return distinct.size() == 3


func _wrong(q: Dictionary) -> int:
	return q.answers[(q.answers.find(q.correct) + 1) % q.answers.size()]


func _submit(m: Sim, side: int, q: Dictionary, value: int) -> StringName:
	return m.answer_question(side, q.token, value, q.ore_id)


func _test_two_players(spec: Array) -> void:
	var m := Sim.new(_rules(spec))
	var receipts: Array = []
	m.refinement_finished.connect(func(side, ore, result, added): receipts.append([side, ore, result, added]))
	m.step(m.rules.collection_seconds)
	var b := m.begin_question(Sim.BLUE)
	var r := m.begin_question(Sim.RED)
	var category: String = spec[2]
	if not _check(_matches_choices(b, category) and _matches_choices(r, category) and b.ore_id != r.ore_id,
			"both kingdoms display three %s choices on independent ores" % category):
		return
	_check(m.answer_question(0, b.token, b.correct, r.ore_id) == &"invalid"
		and _submit(m, 1, b, b.correct) == &"invalid" and _submit(m, 0, b, 9999) == &"invalid",
		"stale, foreign and unoffered %s values consume no attempt" % category)
	_check(_submit(m, 0, b, _wrong(b)) == &"wrong" and _submit(m, 0, b, b.correct) == &"locked"
		and m.active_questions[0].ore_id == b.ore_id and m.active_questions[0].errors == 1,
		"first %s error keeps the original ore for one retry" % category)
	_check(_submit(m, 1, r, r.correct) == &"correct" and _submit(m, 1, r, r.correct) == &"invalid",
		"red ships once while blue retries its %s question" % category)
	m.step(RETURN_TIME - DT)
	_check(m.crystals == [4,4] and m.hero_progress == [0,0] and m.experience == [0,0] and receipts.is_empty(),
		"%s shipment cannot prepay any account" % category)
	m.step(DT)
	_check(receipts == [[1,r.ore_id,&"correct",2]] and m.crystals == [4,6] and m.hero_progress == [0,1]
		and m.experience == [0,10], "only the red castle receives its first-answer %s shipment" % category)
	m.step(m.question_lock_left(0))
	_check(_submit(m, 0, b, b.correct) == &"corrected" and _submit(m, 0, b, b.correct) == &"invalid",
		"the second %s attempt closes input immediately" % category)
	m.step(RETURN_TIME)
	_check(receipts == [[1,r.ore_id,&"correct",2],[0,b.ore_id,&"corrected",1]]
		and m.crystals == [5,6] and m.experience == [5,10] and m.hero_progress == [0,1],
		"correcting a %s question credits one crystal and five XP at the blue castle" % category)
	m.step(m.rules.collection_seconds)
	var next := m.begin_question(0)
	if not _check(_matches_choices(next, category) and next.ore_id != b.ore_id and next.token != b.token,
			"a new %s question requires its own ore" % category):
		return
	_check(_submit(m, 0, next, _wrong(next)) == &"wrong", "new %s ore starts with a fresh attempt" % category)
	m.step(m.rules.first_error_lock_seconds)
	_check(_submit(m, 0, next, _wrong(next)) == &"missed" and _submit(m, 0, next, next.correct) == &"invalid",
		"two %s errors leave no third attempt" % category)
	m.step(m.rules.answer_reveal_seconds + m.rules.collection_seconds)
	_check(receipts.size() == 3 and receipts.back() == [0,next.ore_id,&"missed",0] and m.crystals == [5,6]
		and m.experience == [5,10] and m.hero_progress == [0,1] and m.begin_question(0).ore_id != next.ore_id,
		"only a zero settlement follows two %s errors; local mining resumes" % category)


func _test_computer(spec: Array) -> void:
	var rules := _rules(spec)
	rules.ai_level = 1
	var model := Sim.new(rules, true)
	for stats in model.unit_types:
		rules.locked_unit_ids.append(stats.id) # This fixture observes receipts independently of purchases.
	model.step(rules.collection_seconds)
	var q := model.active_questions[Sim.RED].duplicate(true)
	var human := model.begin_question(Sim.BLUE)
	if not _check(_matches_choices(q, spec[2]) and _matches_choices(human, spec[2]) and model.begin_question(Sim.RED).is_empty(),
			"the computer has its own real %s question" % spec[2]):
		return
	_check(_submit(model, Sim.RED, q, q.correct) == &"invalid", "external input cannot claim the CPU ore")
	_check(_submit(model, Sim.BLUE, human, human.correct) == &"correct", "the solo child can answer %s independently" % spec[2])
	model.step(rules.ai_study_seconds.y)
	_check(model.collection_phase(Sim.RED) == &"returning" and model.crystals == [6,4]
		and model.experience == [10,0] and model.hero_progress == [1,0], "solo and CPU %s deliveries remain independent" % spec[2])
	model.step(RETURN_TIME)
	_check(model.crystals == [6,6] and model.experience == [10,10] and model.hero_progress == [1,1],
		"the AI earns exactly the same first-answer shipment for %s" % spec[2])


func _test_continuous_solo() -> void:
	var rules := Sim.Rules.new()
	rules.preparation_seconds = 0
	var model := Sim.new(rules, true)
	model.step(rules.collection_seconds)
	model.summon(Sim.BLUE, Sim.Stats.Kind.KNIGHT)
	var unit := model.units[0]
	var start := unit.position
	var q := model.begin_question(Sim.BLUE)
	_submit(model, Sim.BLUE, q, _wrong(q))
	model.step(rules.first_error_lock_seconds)
	_check(not model.paused and unit.position != start and _submit(model, Sim.BLUE, q, q.correct) == &"corrected",
		"the knight keeps marching while its player considers a second answer")


func _test_settings_file() -> void:
	var file := FileAccess.create_temp(FileAccess.READ_WRITE)
	var path := file.get_path_absolute()
	var original := Settings.new()
	var old_config := ConfigFile.new()
	old_config.set_value("teacher", "math_level", 0)
	old_config.set_value("teacher", "pause_on_solo_question", true)
	old_config.save(path)
	original.load_settings(path)
	_check(original.math_level == 0 and original.make_match_rules().army_limit == 30
		and not ("pause_on_solo_question" in original) and not ("correct_answer_reward" in original),
		"legacy quiz-pause setting is ignored while other preferences load")
	var changes := {"math_level": 2, "ai_level": 0, "army_limit": 36,
		"voice_enabled": true, "hints_enabled": false}
	_check(original.save_settings(changes, path) == OK, "teacher preferences save")
	var loaded := Settings.new()
	loaded.load_settings(path)
	_check(loaded.math_level == 2 and loaded.ai_level == 0 and loaded.make_match_rules().army_limit == 36
		and not ("voice_enabled" in loaded) and not loaded.hints_enabled, "teacher preferences survive reload")
	original.free()
	loaded.free()
