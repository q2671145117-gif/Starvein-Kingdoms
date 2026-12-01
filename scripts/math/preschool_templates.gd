extends RefCounted
## Pure question construction. Numeric and symbol IDs are for scoring only.
## The board and each option expose a separate, non-verbal token document.
const SHAPES := ["circle", "square", "triangle", "rectangle", "star", "diamond", "apple", "pear"]
const SHAPE_NAMES := ["圆形", "正方形", "三角形", "长方形", "星星", "菱形", "苹果", "梨"]
const COLORS := ["red", "blue", "gold", "green", "purple", "orange"]
const COLOR_NAMES := ["红色", "蓝色", "黄色", "绿色", "紫色", "橙色"]
const OBJECTS := ["apple", "pear", "star", "circle"]
const RELATIONS := ["<", "=", ">"]
const RELATION_NAMES := ["小于", "等于", "大于"]


static func _number(n: int) -> Dictionary:
	return {"kind":"number", "value":n}


static func _sign(sign_text: String) -> Dictionary:
	return {"kind":"symbol", "value":sign_text}


static func _shape(figure: String, color: String, count: int = 1) -> Dictionary:
	return {"kind":"shape", "shape":figure, "color":color, "count":count}


static func _row(tokens: Array) -> Dictionary:
	return {"layout":"row", "tokens":tokens}


static func _item_id(item: Dictionary) -> int:
	return 100 + SHAPES.find(item.shape) * COLORS.size() + COLORS.find(item.color)


static func _spoken(token: Dictionary) -> String:
	match token.kind:
		"number":
			return str(token.value)
		"shape":
			var color: String = COLOR_NAMES[COLORS.find(token.color)]
			var figure: String = SHAPE_NAMES[SHAPES.find(token.shape)]
			return "%d个%s%s" % [token.count, color, figure]
	match token.value:
		"+": return "加"
		"−": return "减"
		"?": return "几"
	return RELATION_NAMES[RELATIONS.find(token.value)]


static func _question(kind: String, correct: int, board: Dictionary, choices: Dictionary,
		speech: String, hint: String, hint_groups: Array) -> Dictionary:
	var choice_speech := {}
	for id: int in choices:
		choice_speech[id] = _spoken(choices[id].tokens[0])
	var visual := PackedStringArray()
	# Text fallback only for a linear row of numerals and mathematical signs.
	if board.layout == "row":
		for token: Dictionary in board.tokens:
			if token.kind == "shape":
				visual.clear()
				break
			visual.append(str(token.value))
	return {"kind":kind, "correct":correct, "draw":board, "choice_graphics":choices, "choice_speech":choice_speech,
		"prompt":"", "visual":" ".join(visual), "speech":speech, "hint":hint, "hint_groups":hint_groups}


static func _numbers(correct: int, low: int, high: int) -> Array[int]:
	var nearby: Array[int] = []
	for n in range(maxi(low, correct - 3), mini(high, correct + 3) + 1):
		if n != correct:
			nearby.append(n)
	nearby.shuffle()
	return [correct, nearby[0], nearby[1]]


static func _number_choices(correct: int, low: int, high: int) -> Dictionary:
	var options := {}
	for n in _numbers(correct, low, high):
		options[n] = _row([_number(n)])
	return options


static func _shape_choices(amounts: Array[int], figure: String, color: String) -> Dictionary:
	var options := {}
	for n in amounts:
		options[n] = _row([_shape(figure, color, n)])
	return options


static func _relation_choices() -> Dictionary:
	var options := {}
	for relation in range(-1, 2):
		options[relation] = _row([_sign(RELATIONS[relation + 1])])
	return options


static func _icons(correct: Dictionary) -> Dictionary:
	var shapes := SHAPES.slice(0, 6)
	shapes.erase(correct.shape)
	shapes.shuffle()
	var choices := {_item_id(correct):_row([correct])}
	for index in 2:
		var other := _shape(shapes[index], correct.color)
		choices[_item_id(other)] = _row([other])
	return choices


static func quantity(counting: bool, digit_match: bool, maximum: int) -> Dictionary:
	var n := randi_range(1, maximum)
	var figure: String = OBJECTS.pick_random()
	var color: String = COLORS.pick_random()
	if counting:
		return _question("count", n, _row([_shape(figure, color, n)]), _number_choices(n,1,maximum),
			"数一数，图里有几个？", "从左往右，每个只数一次。", [n])
	if digit_match:
		return _question("digit_match", n, _row([_number(n)]), _number_choices(n,1,maximum),
			"看这个数字，选出和它相同的数字。", "看看这个数字的形状。", [n])
	return _question("quantity", n, _row([_number(n)]), _shape_choices(_numbers(n,1,maximum),figure,color),
		"看数字，选出数量一样的一组。", "分别数一数每一组。", [n])


static func shape_match() -> Dictionary:
	var figure: String = SHAPES[randi_range(0, 5)]
	var target := _shape(figure, COLORS.pick_random())
	return _question("shape_match", _item_id(target), _row([target]), _icons(target),
		"找出和它形状相同的那一个。", "看看外边的轮廓。", [])


static func pattern(level: int) -> Dictionary:
	var motifs := [[0, 1]]
	if level > 0:
		motifs.append_array([[0, 0, 1], [0, 1, 1], [0, 1, 2]])
	var motif: Array = motifs.pick_random()
	var shapes := SHAPES.duplicate()
	var colors := COLORS.duplicate()
	shapes.shuffle()
	colors.shuffle()
	var icons := []
	for index in 3:
		icons.append(_shape(shapes[index], colors[index]))
	var tokens := []
	for repeat in 2:
		for index: int in motif:
			tokens.append(icons[index])
	# Vary the stopping point as well as the motif: continuing a pattern does
	# not always mean copying its first tile.
	var tail := randi_range(0, motif.size() - 1)
	for index in tail:
		tokens.append(icons[motif[index]])
	var answer: Dictionary = icons[motif[tail]]
	tokens.append(_sign("?"))
	var choices := {}
	for item: Dictionary in icons:
		choices[_item_id(item)] = _row([item])
	var board := {"layout":"pattern", "tokens":tokens, "cycle_length":motif.size()}
	return _question("pattern", _item_id(answer), board, choices,
		"看看图形重复的顺序，接下来是哪一个？", "找一组重复出现的图形。", [])


static func _relation_pair(maximum: int, minimum: int) -> Array[int]:
	var relation := randi_range(-1, 1)
	var low := randi_range(minimum, maximum - 1)
	var high := randi_range(low + 1, maximum)
	if relation == 0:
		var equal := randi_range(minimum, maximum)
		return [equal, equal]
	if relation < 0:
		return [low, high]
	return [high, low]


static func compare_numbers(maximum: int, expression: bool) -> Dictionary:
	var pair := _relation_pair(maximum, 0 if expression else 1)
	var left := pair[0]
	var tokens := [_number(left)]
	if expression:
		var add := randi_range(0,1) == 1
		var known := randi_range(0, left if add else maximum - left)
		tokens = [_number(left - known if add else left + known), _sign("+" if add else "−"), _number(known)]
	tokens.append_array([_sign("?"), _number(pair[1])])
	var speech := PackedStringArray()
	for token: Dictionary in tokens:
		speech.append("和" if token.kind == "symbol" and token.value == "?" else _spoken(token))
	return _question("expression_compare" if expression else "number_compare", signi(left - pair[1]),
		_row(tokens), _relation_choices(), "".join(speech) + "，中间放哪个比较符号？", "先看看两边分别是多少。", [left,pair[1]])


static func compare_objects(level: int) -> Dictionary:
	var figure: String = OBJECTS.pick_random()
	var color: String = COLORS.pick_random()
	var pair := _relation_pair(5 if level == 0 else 10, 1)
	var board := _row([_shape(figure,color,pair[0]), _sign("?"), _shape(figure,color,pair[1])])
	return _question("object_compare",signi(pair[0] - pair[1]),board,_relation_choices(),
		"数数左右两组，中间放哪个比较符号？","可以让左右两边一个对一个。",pair)


static func sequence(neighbor: bool, level: int) -> Dictionary:
	var length := 3 if neighbor else 4
	var reverse := level == 2 and randi_range(0,1) == 1
	var low := randi_range(1, 10 - length + 1)
	var hole := randi_range(0, length - 1)
	var answer := 0
	var tokens := []
	var hints := []
	for i in length:
		var n := low + (length - 1 - i if reverse else i)
		if i == hole:
			answer = n
			tokens.append(_sign("?"))
		else:
			tokens.append(_number(n))
			hints.append(n)
	return _question("neighbor" if neighbor else "sequence",answer,_row(tokens),_number_choices(answer,1,10),
		"看看数字的排列，问号里是哪一个数？","顺着数一数，再看看空着的位置。",hints)


static func object_arithmetic(add: bool) -> Dictionary:
	var whole := randi_range(2,5)
	var part := randi_range(1,whole - 1 if add else whole)
	var a := whole - part if add else whole
	var answer := whole if add else whole - part
	var figure: String = OBJECTS.pick_random()
	var color: String = COLORS.pick_random()
	var tokens := [_shape(figure,color,a), _sign("+" if add else "−"), _shape(figure,color,part), _sign("="), _sign("?")]
	return _question("combine" if add else "remove",answer,_row(tokens),_number_choices(answer,0,5),
		"两组合起来一共有几个？" if add else "从左边拿走右边这么多，还剩几个？",
		"先数左边，再数右边。" if add else "从左边的数量开始，往回数。",[a,part])


static func part_whole() -> Dictionary:
	var total := randi_range(2,10)
	var left := randi_range(1,total-1)
	var values := [total,left,total-left]
	var hole := randi_range(0,2)
	var tokens := []
	var shown := []
	for i in 3:
		if i == hole:
			tokens.append(_sign("?"))
		else:
			tokens.append(_number(values[i]))
			shown.append(values[i])
	var answer: int = values[hole]
	return _question("part_whole",answer,{"layout":"part_whole","tokens":tokens},
		_number_choices(answer,2 if hole == 0 else 1,10 if hole == 0 else 9),"看分合图，问号里填几？",
		"上面是总数，下面两部分合起来就是总数。",shown)


static func equation(add: bool, hole: int, extended: bool) -> Dictionary:
	var total := randi_range(11 if extended else 1,20 if extended else 10)
	var part := randi_range(0,total)
	var values := [total-part,part,total] if add else [total,part,total-part]
	var terms := []
	var spoken := []
	var shown := []
	for i in 3:
		terms.append(_sign("?") if hole == i else _number(values[i]))
		spoken.append("几" if hole == i else str(values[i]))
		if i != hole:
			shown.append(values[i])
	var answer: int = values[hole]
	var board := _row([terms[0], _sign("+" if add else "−"), terms[1], _sign("="), terms[2]])
	return _question("add" if add else "subtract",answer,board,_number_choices(answer,0,20 if extended else 10),
		"%s%s%s等于%s？" % [spoken[0], "加" if add else "减", spoken[1], spoken[2]],
		"从知道的数开始，一步一步数。",shown)
