extends RefCounted

## Each difficulty keeps its own rotation, even when players switch levels mid-round.
enum Difficulty { BEGINNER, INTERMEDIATE, ADVANCED }

const KIND_COUNTS := [3, 3, 4]
const MAX_VALUES := [5, 10, 20]

var _next_kind: Array[int] = [0, 0, 0]


## correct is the answer value, not its index. visual is a single display line.
func make_question(difficulty: int) -> Dictionary:
	var level := clampi(difficulty, Difficulty.BEGINNER, Difficulty.ADVANCED)
	var kind := _next_kind[level]
	_next_kind[level] = (kind + 1) % KIND_COUNTS[level]

	var question: Dictionary
	match level:
		Difficulty.BEGINNER:
			match kind:
				0: question = _count_dots()
				1: question = _match_digit()
				2: question = _compare()
		Difficulty.INTERMEDIATE:
			match kind:
				0: question = _addition(2, 10)
				1: question = _subtraction(2, 10)
				2: question = _split()
		Difficulty.ADVANCED:
			match kind:
				0: question = _addition(11, 20)
				1: question = _subtraction(11, 20)
				2: question = _sequence()
				3: question = _combine()
	var minimum := 1 if level == Difficulty.BEGINNER else 0
	question.answers = _choices(question.correct, minimum, MAX_VALUES[level])
	return question


func _count_dots() -> Dictionary:
	var n := randi_range(1, 5)
	var dots: PackedStringArray = []
	for i in n:
		dots.append("●")
	return _question("count", n, "有几个圆点？", "  ".join(dots),
			"数一数，画面中有几个圆点？", "从左往右，每个圆点只数一次。")


func _match_digit() -> Dictionary:
	var n := randi_range(1, 5)
	return _question("match", n, "找出和题目相同的数字。", str(n),
			"看看题目里的数字，找出和它相同的数字。", "看看数字的形状，再看看选项。")


func _compare() -> Dictionary:
	var a := randi_range(1, 5)
	var b := randi_range(1, 4)
	if b >= a:
		b += 1
	var larger := randi_range(0, 1) == 1
	var word := "大" if larger else "小"
	return _question("compare", maxi(a, b) if larger else mini(a, b),
			"这两个数，哪个更%s？" % word, "%d    %d" % [a, b],
			"%d 和 %d，哪个数更%s？" % [a, b, word], "从一数到五，先数到的比较小。")


func _addition(minimum_sum: int, maximum_sum: int) -> Dictionary:
	var total := randi_range(minimum_sum, maximum_sum)
	var a := randi_range(1, total - 1)
	var b := total - a
	return _question("add", total, "加起来是多少？", "%d + %d = ?" % [a, b],
			"%d 加 %d 等于几？" % [a, b], "从 %d 开始，再往后数 %d 下。" % [maxi(a, b), mini(a, b)])


func _subtraction(minimum_total: int, maximum_total: int) -> Dictionary:
	var total := randi_range(minimum_total, maximum_total)
	var removed := randi_range(1, total)
	return _question("subtract", total - removed, "还剩多少？", "%d − %d = ?" % [total, removed],
			"%d 减 %d 还剩多少？" % [total, removed], "从 %d 开始，往回数 %d 下。" % [total, removed])


func _split() -> Dictionary:
	var total := randi_range(2, 10)
	var part := randi_range(1, total - 1)
	return _question("split", total - part, "问号里填几？", "%d = %d + ?" % [total, part],
			"%d 分成两份，一份是 %d，另一份是几？" % [total, part],
			"从 %d 接着数到 %d，还差几步？" % [part, total])


func _sequence() -> Dictionary:
	var stride := randi_range(1, 3)
	var start := randi_range(1, 20 - 3 * stride)
	var a := start + stride
	var b := a + stride
	return _question("sequence", b + stride, "每次加 %d，下一个数是几？" % stride,
			"%d    %d    %d    ?" % [start, a, b],
			"%d，%d，%d。每次加 %d，下一个数是几？" % [start, a, b, stride],
			"从最后一个数开始，照同样的步子往前数。")


func _combine() -> Dictionary:
	var each := randi_range(2, 8)
	var extra := randi_range(1, mini(4, 20 - 2 * each))
	return _question("combine", 2 * each + extra, "两篮苹果，再加散放的，共几个？",
			"每篮 %d 个   散放 %d 个" % [each, extra],
			"两篮苹果，每篮 %d 个，旁边还有 %d 个，一共有几个？" % [each, extra],
			"先数两篮，再把旁边的加上。")


func _question(kind: String, correct: int, prompt: String, visual: String,
		speech: String, hint: String) -> Dictionary:
	return {"kind": kind, "correct": correct, "prompt": prompt,
			"visual": visual, "speech": speech, "hint": hint}


func _choices(correct: int, minimum: int, maximum: int) -> Array[int]:
	var nearby: Array[int] = []
	for n in range(maxi(minimum, correct - 3), mini(maximum, correct + 3) + 1):
		if n != correct:
			nearby.append(n)
	nearby.shuffle()
	var answers: Array[int] = [correct, nearby[0], nearby[1]]
	answers.shuffle()
	return answers
