extends RefCounted

## Each difficulty keeps its own rotation, even when players switch levels mid-round.
enum Difficulty { BEGINNER, INTERMEDIATE, ADVANCED }

enum Form {
	ADD_RESULT = 1, SUB_RESULT = 2, ADD_FIRST = 4, ADD_SECOND = 8, SUB_SECOND = 16, SUB_FIRST = 32,
	COUNT = 64, MATCH = 128, COMPARE = 256, SEQUENCE = 512, COMBINE = 1024,
}
const EQUATIONS := [Form.ADD_RESULT, Form.SUB_RESULT, Form.ADD_FIRST, Form.ADD_SECOND, Form.SUB_SECOND, Form.SUB_FIRST]
const FORMS := EQUATIONS + [Form.COUNT, Form.MATCH, Form.COMPARE, Form.SEQUENCE, Form.COMBINE]
const MAX_VALUES := [5, 10, 20]
const RECENT_LIMIT := 8

var _next_kind: Array[int] = [0, 0, 0]
var _recent: Array[String] = []


## A zero mask uses the default rotation for the selected difficulty.
func make_question(difficulty: int, form_mask: int = 0) -> Dictionary:
	var level := clampi(difficulty, Difficulty.BEGINNER, Difficulty.ADVANCED)
	var forms: Array = EQUATIONS.duplicate()
	match level:
		Difficulty.BEGINNER:
			forms.assign([Form.COUNT, Form.MATCH, Form.COMPARE] + EQUATIONS)
		Difficulty.ADVANCED:
			forms.append_array([Form.SEQUENCE, Form.COMBINE])
	if form_mask != 0:
		var configured := FORMS.filter(func(form: int): return (form_mask & form) != 0)
		if level != Difficulty.ADVANCED:
			configured = configured.filter(func(form: int): return form != Form.SEQUENCE and form != Form.COMBINE)
		if not configured.is_empty():
			forms = configured
	var question: Dictionary
	var signature := ""
	var minimum := 1 if level == Difficulty.BEGINNER else 0
	var maximum: int = MAX_VALUES[level]
	# Try the next allowed form if a small question pool is temporarily exhausted.
	# Retain the oldest candidate as a fallback when a teacher selects a very small pool.
	var oldest := _recent.size()
	for offset in forms.size():
		var index := (_next_kind[level] + offset) % forms.size()
		for attempt in 24:
			var candidate := _generate(forms[index], minimum, maximum)
			var key: String = candidate.prompt + "|" + candidate.visual
			var seen := _recent.find(key)
			if seen < oldest:
				oldest = seen
				question = candidate
				signature = key
			if seen == -1:
				_next_kind[level] = (index + 1) % forms.size()
				break
		if oldest == -1:
			break
	_recent.erase(signature)
	_recent.append(signature)
	if _recent.size() > RECENT_LIMIT:
		_recent.pop_front()
	question.answers = _choices(question.correct, minimum, maximum)
	return question


func _generate(form: int, minimum: int, maximum: int) -> Dictionary:
	match form:
		Form.COUNT: return _count_dots()
		Form.MATCH: return _match_digit()
		Form.COMPARE: return _compare()
		Form.SEQUENCE: return _sequence()
		Form.COMBINE: return _combine()
	return _arithmetic(form, minimum, maximum)


func _arithmetic(form: int, minimum: int, maximum: int) -> Dictionary:
	var total := randi_range(11 if maximum == 20 else 2, maximum)
	var part := randi_range(1, total - minimum)
	var addition := form in [Form.ADD_RESULT, Form.ADD_FIRST, Form.ADD_SECOND]
	var numbers := [total, part, total - part]
	if addition:
		part = mini(part, total - 1)
		numbers = [total - part, part, total]
	var missing := 2
	if form in [Form.ADD_FIRST, Form.SUB_FIRST]:
		missing = 0
	elif form in [Form.ADD_SECOND, Form.SUB_SECOND]:
		missing = 1
	var terms := PackedStringArray()
	var spoken := PackedStringArray()
	for i in numbers.size():
		terms.append("?" if i == missing else str(numbers[i]))
		spoken.append("几" if i == missing else str(numbers[i]))
	var hint := ""
	match form:
		Form.ADD_RESULT: hint = "从 %d 开始，再往后数 %d 下。" % [numbers[0], numbers[1]]
		Form.SUB_RESULT: hint = "从 %d 开始，往回数 %d 下。" % [numbers[0], numbers[1]]
		Form.ADD_FIRST, Form.ADD_SECOND: hint = "从 %d 数到 %d，还差几步？" % [numbers[1 - missing], total]
		Form.SUB_SECOND: hint = "从 %d 数到 %d，还差几步？" % [numbers[2], total]
		Form.SUB_FIRST: hint = "把 %d 和 %d 加起来。" % [numbers[1], numbers[2]]
	var operation := "+" if addition else "−"
	var groups: Array[int] = []
	for i in numbers.size():
		if i != missing:
			groups.append(numbers[i])
	return _question("add" if addition else "subtract", numbers[missing], "问号里填几？",
		"%s %s %s = %s" % [terms[0], operation, terms[1], terms[2]],
		"%s %s %s 等于 %s？" % [spoken[0], "加" if addition else "减", spoken[1], spoken[2]], hint, groups)


func _count_dots() -> Dictionary:
	var n := randi_range(1, 5)
	var dots: PackedStringArray = []
	for i in n:
		dots.append("●")
	return _question("count", n, "有几个圆点？", "  ".join(dots),
			"数一数，画面中有几个圆点？", "从左往右，每个圆点只数一次。", [n])


func _match_digit() -> Dictionary:
	var n := randi_range(1, 5)
	return _question("match", n, "找出和题目相同的数字。", str(n),
			"看看题目里的数字，找出和它相同的数字。", "看看数字的形状，再看看选项。", [n])


func _compare() -> Dictionary:
	var a := randi_range(1, 5)
	var b := randi_range(1, 4)
	if b >= a:
		b += 1
	var larger := randi_range(0, 1) == 1
	var word := "大" if larger else "小"
	return _question("compare", maxi(a, b) if larger else mini(a, b),
			"这两个数，哪个更%s？" % word, "%d    %d" % [a, b],
			"%d 和 %d，哪个数更%s？" % [a, b, word], "从一数到五，先数到的比较小。", [a, b])


func _sequence() -> Dictionary:
	var stride := randi_range(1, 3)
	var start := randi_range(1, 20 - 3 * stride)
	var a := start + stride
	var b := a + stride
	return _question("sequence", b + stride, "每次加 %d，下一个数是几？" % stride,
			"%d    %d    %d    ?" % [start, a, b],
			"%d，%d，%d。每次加 %d，下一个数是几？" % [start, a, b, stride],
			"从最后一个数开始，照同样的步子往前数。", [b, stride])


func _combine() -> Dictionary:
	var each := randi_range(2, 8)
	var extra := randi_range(1, mini(4, 20 - 2 * each))
	return _question("combine", 2 * each + extra, "两篮苹果，再加散放的，共几个？",
			"每篮%d个  散放%d个" % [each, extra],
			"两篮苹果，每篮 %d 个，旁边还有 %d 个，一共有几个？" % [each, extra],
			"先数两篮，再把旁边的加上。", [each, each, extra])


func _question(kind: String, correct: int, prompt: String, visual: String,
		speech: String, hint: String, groups: Array[int]) -> Dictionary:
	return {"kind": kind, "correct": correct, "prompt": prompt,
			"visual": visual, "speech": speech, "hint": hint, "hint_groups": groups}


func _choices(correct: int, minimum: int, maximum: int) -> Array[int]:
	var nearby: Array[int] = []
	for n in range(maxi(minimum, correct - 3), mini(maximum, correct + 3) + 1):
		if n != correct:
			nearby.append(n)
	nearby.shuffle()
	var answers: Array[int] = [correct, nearby[0], nearby[1]]
	answers.shuffle()
	return answers
