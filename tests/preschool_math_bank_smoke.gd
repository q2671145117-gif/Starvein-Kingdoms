extends "res://tests/smoke.gd"
## Sample the real bank, then solve the visible tokens against all three visible
## choices. The oracle never takes the answer from the generator's solution.

const Bank := preload("res://scripts/math/question_bank.gd")
const SEEDS := [20261201, 839057]
const SAMPLE := 6000
const WEIGHTS := [
	{"count": 35, "quantity": 25, "digit_match": 15, "shape_match": 15, "pattern": 10},
	{"quantity": 20, "compare": 20, "sequence": 25, "combine": 15, "remove": 10, "pattern": 10},
	{"add": 15, "subtract": 15, "part_whole": 30, "unknown": 15, "compare": 10, "sequence": 10, "pattern": 5},
]
const SHAPES := ["circle", "square", "triangle", "rectangle", "star", "diamond", "apple", "pear"]
const COLORS := ["red", "blue", "gold", "green", "purple", "orange"]
const SYMBOLS := ["+", "−", "=", "<", ">", "?"]
const RELATIONS := {-1: "<", 0: "=", 1: ">"}
const FORM_KINDS := {
	Bank.Form.COUNT:"count", Bank.Form.MATCH:"digit_match", Bank.Form.COMPARE:"number_compare", Bank.Form.SEQUENCE:"sequence",
	Bank.Form.COMBINE:"combine", Bank.Form.NUM_TO_GROUP:"quantity", Bank.Form.MATCH_SHAPE:"shape_match", Bank.Form.PATTERN:"pattern",
	Bank.Form.OBJECT_COMPARE:"object_compare", Bank.Form.REMOVE:"remove", Bank.Form.PART_WHOLE:"part_whole",
	Bank.Form.NEIGHBOR:"neighbor", Bank.Form.EXPRESSION_COMPARE:"expression_compare",
}
const ARITHMETIC_FORMS := {
	Bank.Form.ADD_RESULT:["add", 4], Bank.Form.SUB_RESULT:["subtract", 4], Bank.Form.ADD_FIRST:["add", 0],
	Bank.Form.SUB_FIRST:["subtract", 0], Bank.Form.ADD_SECOND:["add", 2], Bank.Form.SUB_SECOND:["subtract", 2],
}
const BAD := -10000

var _report: Dictionary = {"sample_per_class_per_seed": SAMPLE, "seeds": SEEDS, "runs": [], "masks": []}
var _violations := {}
var _examples: Array[String] = []
var _case := ""
var _index := 0
var _total := 0


func _run() -> void:
	for run_seed: int in SEEDS:
		for level in 3:
			_sample_class(level, run_seed)
	for level in 3:
		_sample_masks(level)
	_test_small_pool()
	_report.total_generated = _total
	_report.violations = _violations
	_report.examples = _examples
	_check(_violations.is_empty(), "all visible question-and-choice audits pass: %s" % [_violations])
	for example in _examples:
		print("BANK SAMPLE ERROR ", example)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):
			var file := FileAccess.open(arg.trim_prefix("--report="), FileAccess.WRITE)
			if file == null:
				_check(false, "write the requested statistical report")
			else:
				file.store_string(JSON.stringify(_report, "\t", true, true) + "\n")
	print("BANK TOTAL ", _total, " generated; violations=", _violations)
	_finish()


func _fail(rule: String, detail: Variant) -> void:
	_violations[rule] = int(_violations.get(rule, 0)) + 1
	if _examples.size() < 24:
		_examples.append("%s #%d %s: %s" % [_case, _index, rule, detail])


func _tally(counts: Dictionary, key: Variant) -> void:
	counts[key] = int(counts.get(key, 0)) + 1


func _norm(symbol: Variant) -> String:
	return str(symbol).replace("＝", "=").replace("＜", "<").replace("＞", ">").replace("-", "−").replace("＋", "+").replace("？", "?")


func _shape(t: Dictionary) -> String:
	return "%s:%s" % [t.get("shape", ""), t.get("color", "")]


func _symbol(t: Dictionary) -> String:
	return _norm(t.get("value", "")) if t.get("kind") == "symbol" else ""


func _blank(t: Dictionary) -> bool:
	return _symbol(t) in ["?", "□"]


func _amount(t: Dictionary) -> int:
	if t.get("kind") == "shape":
		return t.get("count", BAD)
	if t.get("kind") == "number":
		return t.get("value", BAD)
	return BAD


func _glyph_id(t: Dictionary, kind: String) -> int:
	match t.get("kind"):
		"number": return int(t.value)
		"symbol": return int(RELATIONS.find_key(_symbol(t))) if _symbol(t) in RELATIONS.values() else BAD
		"shape":
			if kind not in ["pattern", "shape_match"]:
				return int(t.count)
			if t.count == 1:
				return 100 + SHAPES.find(t.shape) * COLORS.size() + COLORS.find(t.color)
	return BAD


func _legal_token(t: Dictionary, level: int, maximum: int) -> bool:
	match t.get("kind"):
		"number": return t.get("value") is int and t.value >= (1 if level == 0 else 0) and t.value <= maximum
		"symbol": return t.get("value") is String and _symbol(t) in SYMBOLS
		"shape": return t.get("shape") in SHAPES and t.get("color") in COLORS and t.get("count") is int and t.count >= 1 and t.count <= maximum
	return false


func _equation_value(tokens: Array) -> int:
	if tokens.size() == 1:
		return _amount(tokens[0])
	if tokens.size() != 3:
		return BAD
	var a := _amount(tokens[0])
	var b := _amount(tokens[2])
	if a < 0 or b < 0:
		return BAD
	match _symbol(tokens[1]):
		"+": return a + b
		"−": return a - b
	return BAD


func _equation_satisfied(tokens: Array, maximum: int) -> bool:
	for i in range(1, tokens.size() - 1):
		var sign_text := _symbol(tokens[i])
		if sign_text not in RELATIONS.values():
			continue
		var a := _equation_value(tokens.slice(0, i))
		var b := _equation_value(tokens.slice(i + 1))
		if a < 0 or b < 0 or a > maximum or b > maximum:
			return false
		return a < b if sign_text == "<" else (a > b if sign_text == ">" else a == b)
	return false


func _pattern(tokens: Array, candidate: Dictionary, level: int) -> bool:
	if candidate.get("kind") != "shape" or candidate.get("count") != 1 or not _blank(tokens.back()):
		return false
	var shown: Array[String] = []
	for piece in tokens.slice(0, -1):
		if piece.kind != "shape" or piece.count != 1:
			return false
		shown.append(_shape(piece))
	for period: int in ([2] if level == 0 else [2, 3]):
		if shown.size() < 2 * period:
			continue
		var block := shown.slice(0, period)
		if block[0] == block[1] and (period == 2 or block[1] == block[2]):
			continue
		if period == 3 and block[0] == block[2]:
			continue # AB, AAB, ABB or ABC.
		var repeats := true
		for i in range(period, shown.size()):
			repeats = repeats and shown[i] == block[i % period]
		if repeats and _shape(candidate) == block[shown.size() % period]:
			return true
	return false


func _fits(kind: String, raw: Array, choice: Dictionary, level: int, maximum: int) -> bool:
	if raw.is_empty():
		return false
	if kind == "pattern":
		return _pattern(raw, choice, level)
	if kind in ["count", "quantity", "digit_match", "shape_match"]:
		var subject: Array = raw.filter(func(t): return not _blank(t) and t.kind != "symbol")
		if subject.size() != 1:
			return false
		match kind:
			"count": return subject[0].kind == "shape" and choice.kind == "number" and subject[0].count == choice.value
			"quantity": return subject[0].kind == "number" and choice.kind == "shape" and subject[0].value == choice.count
			"digit_match": return subject[0].kind == "number" and choice.kind == "number" and subject[0].value == choice.value
			"shape_match": return subject[0].kind == "shape" and choice.kind == "shape" and _shape(subject[0]) == _shape(choice)
	var line := raw.duplicate()
	var blanks := 0
	var hole := -1
	for i in line.size():
		if _blank(line[i]):
			blanks += 1
			hole = i
			line[i] = choice
	if blanks != 1:
		return false
	match kind:
		"part_whole":
			if line.size() != 3 or choice.kind != "number":
				return false
			var total := _amount(line[0])
			var a := _amount(line[1])
			var b := _amount(line[2])
			return total >= 2 and total <= 10 and a > 0 and b > 0 and a + b == total
		"sequence", "neighbor":
			if line.size() < 3 or choice.kind != "number":
				return false
			var step_size := _amount(line[1]) - _amount(line[0])
			if step_size == 0 or (kind == "neighbor" and absi(step_size) != 1):
				return false
			for i in range(1, line.size()):
				if line[i].kind != "number" or _amount(line[i]) - _amount(line[i - 1]) != step_size:
					return false
			return true
		"add", "subtract", "combine", "remove":
			var operator := "+" if kind in ["add", "combine"] else "−"
			if line.size() != 5 or _symbol(line[1]) != operator or _symbol(line[3]) != "=" or hole not in [0, 2, 4]:
				return false
			if kind in ["combine", "remove"] and (raw[0].kind != "shape" or raw[2].kind != "shape"):
				return false
			return _equation_satisfied(line, 5 if kind in ["combine", "remove"] else maximum)
		"object_compare", "number_compare", "expression_compare":
			return _equation_satisfied(line, maximum)
	return false


func _family(q: Dictionary, level: int) -> String:
	match q.kind:
		"count": return "count" if level == 0 else "quantity"
		"quantity", "digit_match", "shape_match", "pattern", "combine", "remove", "part_whole": return q.kind
		"sequence", "neighbor": return "sequence"
		"object_compare": return "object_compare" if level == 0 else "compare"
		"number_compare", "expression_compare": return "compare"
		"add", "subtract":
			var tokens: Array = q.draw.tokens
			if int(q.form) == Bank.Form.EXTEND20:
				return "extend20"
			return q.kind if tokens.size() == 5 and _blank(tokens.back()) else "unknown"
	return ""


func _audit(q: Dictionary, level: int, allowed: int, recent: Array, check_recent: bool) -> String:
	_total += 1
	for key in ["kind", "family", "form", "draw", "answers", "correct", "choice_graphics", "speech", "hint"]:
		if not q.has(key):
			_fail("missing field", key)
			return ""
	if not str(q.get("prompt", "")).is_empty():
		_fail("child-facing prompt is pictorial", q.prompt)
	if not String(q.get("visual", "")).is_empty():
		for glyph: String in q.visual:
			if not glyph in "0123456789 +−=?<>":
				_fail("numeric display fallback contains only mathematical signs and numerals", q.visual)
				break
	if q.speech.is_empty() or q.hint.is_empty():
		_fail("accessible speech and hint", q.kind)
	if (int(q.form) & allowed) == 0 or (int(q.form) & (int(q.form) - 1)) != 0:
		_fail("only a single authorized form", q.form)
	var maximum := 20 if int(q.form) == Bank.Form.EXTEND20 else (5 if level == 0 or q.kind in ["combine", "remove"] else 10)
	if not q.draw.has("tokens") or not q.draw.tokens is Array or q.draw.tokens.is_empty():
		_fail("visual structure", q.draw)
		return ""
	var raw: Array = q.draw.tokens
	if FORM_KINDS.has(q.form) and FORM_KINDS[q.form] != q.kind:
		_fail("selected teacher bit matches the visible exercise", [q.form, q.kind])
	if ARITHMETIC_FORMS.has(q.form):
		var expected: Array = ARITHMETIC_FORMS[q.form]
		if q.kind != expected[0] or raw.size() != 5 or not _blank(raw[expected[1]]):
			_fail("selected arithmetic sign and missing position match the teacher bit", [q.form, q.draw])
	for t in raw:
		if not t is Dictionary or not _legal_token(t, level, maximum):
			_fail("question token, range, or visible wording", raw)
			return ""
	var family := _family(q, level)
	if family != q.family:
		_fail("visible template has the declared family", [family, q.kind, q.family, raw])
	if q.kind == "part_whole" and q.draw.get("layout") != "part_whole":
		_fail("tree presentation carries total and two parts", q.draw)
	var seen := {}
	var matches: Array[int] = []
	var outlines := {}
	var answer_style := ""
	if q.answers.size() != 3 or q.choice_graphics.size() != 3:
		_fail("three choices", [q.answers, q.choice_graphics])
	for id in q.answers:
		var graphic: Dictionary = q.choice_graphics.get(id, {})
		var option: Array = graphic.get("tokens", [])
		if not id is int or seen.has(id) or option.size() != 1 or not _legal_token(option[0], level, maximum):
			_fail("unique legal answer artwork", [id, option])
			continue
		seen[id] = true
		if str(q.get("choice_speech", {}).get(id, "")).is_empty():
			_fail("each visible answer has an accessible pronunciation", [q.kind, id])
		answer_style = option[0].kind
		if q.kind in ["shape_match", "pattern"]:
			if outlines.has(option[0].shape):
				_fail("shape choices distinguishable by outline alone", q.choice_graphics)
			outlines[option[0].shape] = true
		if option[0].kind == "number" or q.kind == "quantity":
			if absi(id - int(q.correct)) > 3:
				_fail("numeric distractor is within three of answer", [id, q.correct, q.kind])
		if _glyph_id(option[0], q.kind) != id:
			_fail("visible image matches the assigned input ID", [q.kind, id, option])
		if _fits(q.kind, raw, option[0], level, maximum):
			matches.append(id)
	if matches.size() != 1 or matches[0] != q.correct:
		_fail("exactly one satisfying visible answer", [q.kind, q.draw, q.choice_graphics, q.correct, matches])
	if q.kind in ["number_compare", "expression_compare", "object_compare"]:
		var hole := raw.find_custom(_blank)
		if hole != raw.size() - 2 or not (seen.has(-1) and seen.has(0) and seen.has(1)):
			_fail("each comparison has three distinct relation signs and a relation blank", [q.draw, q.answers])
		if q.kind == "object_compare" and (raw.size() != 3 or raw[0].kind != "shape" or raw[2].kind != "shape"):
			_fail("object comparison shows two countable groups", q.draw)
		for id in q.answers:
			var graphic: Array = q.choice_graphics.get(id, {}).get("tokens", [])
			if graphic.size() != 1 or graphic[0].kind != "symbol" or RELATIONS.get(id, "") != _symbol(graphic[0]):
				_fail("all comparison choices are the displayed mathematical signs", [id, graphic])
	# A visible numeral with object-group answers is a different operation from copying
	# that same numeral using numeral answers. Do not use the bank's deduplication key.
	var signature := answer_style + "|" + JSON.stringify(q.draw)
	if check_recent and signature in recent:
		_fail("same visible prompt repeated within recent window", signature)
	recent.append(signature)
	if recent.size() > Bank.RECENT_LIMIT:
		recent.pop_front()
	return family


func _sample_class(level: int, run_seed: int) -> void:
	_case = "default/class=%d/seed=%d" % [level, run_seed]
	seed(run_seed)
	var bank := Bank.new()
	var expected: Dictionary = WEIGHTS[level]
	var family_counts := {}
	var slot_counts := [0, 0, 0]
	var by_family := {}
	var relation_slots := [0, 0, 0]
	var recent := []
	for n in SAMPLE:
		_index = n
		var q := bank.make_question(level)
		var family := _audit(q, level, Bank.default_mask(level), recent, true)
		_tally(family_counts, family)
		var slot: int = q.answers.find(q.correct)
		if slot >= 0 and slot < 3:
			slot_counts[slot] += 1
			if not by_family.has(family):
				by_family[family] = [0, 0, 0]
			by_family[family][slot] += 1
			if q.kind in ["number_compare", "expression_compare", "object_compare"]:
				relation_slots[slot] += 1
	_check(family_counts.size() == expected.size(), "class %d only contains its prescribed default families, seed %d" % [level, run_seed])
	for family: String in expected:
		var proportion := float(expected[family]) / 100.0
		var tolerance := 5.0 * sqrt(SAMPLE * proportion * (1.0 - proportion))
		_check(absf(float(family_counts.get(family, 0)) - SAMPLE * proportion) <= tolerance,
			"%s family %s is within a five-standard-deviation sampling interval" % [_case, family])
		var positions: Array = by_family.get(family, [0, 0, 0])
		_check(_balanced(positions), "%s family %s places correct choices in all three slots" % [_case, family])
	_check(_balanced(slot_counts), "%s all correct positions have the expected one-third probability" % _case)
	if level > 0:
		_check(_balanced(relation_slots), "%s relation answers have no fixed slot" % _case)
	var row := {"class": level, "seed": run_seed, "n": SAMPLE, "expected_percent": expected, "counts": family_counts,
		"correct_positions": slot_counts, "positions_by_family": by_family, "relation_positions": relation_slots}
	_report.runs.append(row)
	print("BANK DEFAULT ", JSON.stringify(row))


func _balanced(counts: Array) -> bool:
	var n := int(counts[0]) + int(counts[1]) + int(counts[2])
	for count: int in counts:
		if count == 0 or absf(count - n / 3.0) > 5.0 * sqrt(n * 2.0 / 9.0):
			return false
	return true


func _sample_masks(level: int) -> void:
	var menu := Bank.menu(level)
	var allowed := Bank.available_mask(level)
	var defaults := Bank.default_mask(level)
	var seen_families := {}
	var expected_keys: Array = WEIGHTS[level].keys()
	if level == 0:
		expected_keys.append_array(["object_compare", "compare"])
	if level == 2:
		expected_keys.append("extend20")
	var menu_union := 0
	var default_union := 0
	for entry: Dictionary in menu:
		_check(entry.key in expected_keys and not seen_families.has(entry.key), "teacher family is available once in the right class")
		seen_families[entry.key] = true
		_check(entry.weight == WEIGHTS[level].get(entry.key, 0), "teacher family exposes the correct configured weight")
		_check((menu_union & int(entry.mask)) == 0 and int(entry.mask) > 0, "each template belongs to one teacher checkbox per class")
		menu_union |= int(entry.mask)
		if entry.weight > 0:
			default_union |= int(entry.mask)
	_check(seen_families.size() == expected_keys.size() and menu_union == allowed and default_union == defaults,
		"teacher menu exactly covers the authorized forms, including opt-ins")

	var bank := Bank.new()
	seed(563217 + level)
	var all_forms := {}
	var focus := {"motifs": {}, "tree_blanks": {}, "extended_totals": {}, "relation_ids": {}, "directions": {}}
	for i in 31:
		var bit := 1 << i
		if (bit & allowed) == 0:
			continue
		_case = "class=%d/form=%d" % [level, bit]
		var recent := []
		for n in 144:
			_index = n
			var q := bank.make_question(level, bit)
			_audit(q, level, bit, recent, false)
			_tally(all_forms, int(q.form))
			_measure_features(q, focus)
	var motifs := ["AB"] if level == 0 else ["AB", "AAB", "ABB", "ABC"]
	_check(focus.motifs.size() == motifs.size() and motifs.all(func(m): return focus.motifs.has(m)),
		"patterns visibly cover exactly the allowed repeat motifs for this class")
	_check(focus.relation_ids.size() == 3, "less-than, greater-than and equality can each be the correct symbol")
	if level == 2:
		_check(focus.tree_blanks.size() == 3, "senior trees can query total, left and right parts")
		_check(focus.extended_totals.has(20) and focus.extended_totals.has(11), "20-range extension reaches both ends of its 11–20 whole-number range")
		_check(focus.directions.has(-1) and focus.directions.has(1), "senior sequences include ascending and descending orders")

	# The teacher controls complete families. Try every combination, plus a stale bit
	# on odd combinations to verify old/foreign configuration is safely filtered.
	var settings_count := 1 << menu.size()
	for combo in settings_count:
		var selected := 0
		for i in menu.size():
			if combo & (1 << i):
				selected |= int(menu[i].mask)
		var permitted := selected if selected else defaults
		var passed_mask := selected | ((1 << 29) if combo % 2 == 1 or combo == 0 else 0)
		var recent := []
		_case = "class=%d/checkbox-set=%d" % [level, combo]
		for n in 9:
			_index = n
			_audit(bank.make_question(level, passed_mask), level, permitted, recent, false)
	_report.masks.append({"class":level, "teacher_combinations":settings_count, "forms":all_forms, "coverage":focus})


func _measure_features(q: Dictionary, coverage: Dictionary) -> void:
	var tokens: Array = q.draw.tokens
	var hole := tokens.find_custom(_blank)
	if q.kind == "pattern":
		var period: int = q.draw.get("cycle_length", 0)
		if period not in [2, 3] or tokens.size() < 2 * period + 1:
			_fail("pattern grouping shows two complete legal cycles", q.draw)
			return
		var motif := ""
		var distinguishable_shapes := {}
		var lookup := {}
		for t: Dictionary in tokens.slice(0, period):
			var icon := _shape(t)
			if not lookup.has(icon):
				if distinguishable_shapes.has(t.shape):
					_fail("different motifs also differ without color", q.draw)
				distinguishable_shapes[t.shape] = true
				lookup[icon] = "ABC"[lookup.size()]
			motif += str(lookup[icon])
		_tally(coverage.motifs, motif)
	elif q.kind == "part_whole":
		_tally(coverage.tree_blanks, hole)
	elif q.form == Bank.Form.EXTEND20:
		var total: int = q.correct if q.kind == "add" else _amount(tokens[0])
		if total < 11 or total > 20:
			_fail("extended arithmetic has an 11–20 whole", q.draw)
		_tally(coverage.extended_totals, total)
	elif q.kind in ["number_compare", "expression_compare", "object_compare"]:
		_tally(coverage.relation_ids, int(q.correct))
	elif q.kind in ["sequence", "neighbor"]:
		var start := int(q.correct) if hole == 0 else _amount(tokens[0])
		var end := int(q.correct) if hole == tokens.size()-1 else _amount(tokens.back())
		_tally(coverage.directions, signi(end - start))


func _test_small_pool() -> void:
	_case = "preschool/five-numeral-pool"
	var bank := Bank.new()
	seed(SEEDS[0])
	var last_position := {}
	var minimum_gap := 240
	var first_cycle := {}
	for n in 240:
		_index = n
		var q := bank.make_question(0, Bank.Form.MATCH)
		_total += 1
		var numeral := _amount(q.draw.tokens[0])
		if last_position.has(numeral):
			minimum_gap = mini(minimum_gap, n - int(last_position[numeral]))
		last_position[numeral] = n
		if n < 5:
			first_cycle[numeral] = true
	_check(first_cycle.size() == 5 and last_position.size() == 5, "five-value-only pool initially visits every numeral")
	_check(minimum_gap >= 4, "exhausted five-value pool reuses older numerals without immediate or clustered repetitions")
	_report.small_pool = {"generated":240, "distinct":last_position.size(), "minimum_observed_repeat_distance":minimum_gap}
