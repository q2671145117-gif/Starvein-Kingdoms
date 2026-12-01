extends RefCounted
## Only the selected grade contributes templates. Subforms share the probability
## of their teaching family, so e.g. four missing-term forms do not quadruple it.
const Templates := preload("res://scripts/math/preschool_templates.gd")

enum Difficulty { BEGINNER, INTERMEDIATE, ADVANCED }
enum Form {
	ADD_RESULT = 1, SUB_RESULT = 2, ADD_FIRST = 4, ADD_SECOND = 8, SUB_SECOND = 16, SUB_FIRST = 32,
	COUNT = 64, MATCH = 128, COMPARE = 256, SEQUENCE = 512, COMBINE = 1024,
	NUM_TO_GROUP = 2048, MATCH_SHAPE = 4096, PATTERN = 8192, OBJECT_COMPARE = 16384, REMOVE = 32768,
	PART_WHOLE = 65536, NEIGHBOR = 131072, EXPRESSION_COMPARE = 262144, EXTEND20 = 524288,
}
const EQUATIONS := [Form.ADD_RESULT, Form.SUB_RESULT, Form.ADD_FIRST, Form.ADD_SECOND, Form.SUB_SECOND, Form.SUB_FIRST]
const MAX_VALUES := [5, 10, 10] # Grade defaults. Only the optional senior extension reaches 20.
const RECENT_LIMIT := 8
const OPTIONAL_WEIGHT := 10
const FORM_LABELS := {
	Form.ADD_RESULT:"加法", Form.SUB_RESULT:"减法", Form.ADD_FIRST:"加法缺首项", Form.ADD_SECOND:"加法缺次项",
	Form.SUB_FIRST:"减法缺首项", Form.SUB_SECOND:"减法缺次项", Form.COUNT:"数一数", Form.MATCH:"相同数字",
	Form.COMPARE:"数字比较", Form.SEQUENCE:"数字顺序", Form.COMBINE:"实物合并", Form.NUM_TO_GROUP:"数字选实物",
	Form.MATCH_SHAPE:"相同图形", Form.PATTERN:"图形规律", Form.OBJECT_COMPARE:"实物比较", Form.REMOVE:"实物减少",
	Form.PART_WHOLE:"分与合", Form.NEIGHBOR:"相邻数", Form.EXPRESSION_COMPARE:"算式比较", Form.EXTEND20:"20以内加减",
}
# [family key, teacher label, underlying form bits, default weight]; zero marks opt-in.
const GRADES := [
	[
		["count","5以内点数",Form.COUNT,35], ["quantity","数字选实物",Form.NUM_TO_GROUP,25],
		["digit_match","相同数字",Form.MATCH,15], ["shape_match","图形配对",Form.MATCH_SHAPE,15],
		["pattern","简单排列规律",Form.PATTERN,10], ["object_compare","实物数量比较",Form.OBJECT_COMPARE,0],
		["compare","数学符号比较",Form.COMPARE,0],
	], [
		["quantity","10以内点数与数量对应",Form.COUNT | Form.NUM_TO_GROUP,20],
		["compare","10以内数量与数字比较",Form.COMPARE | Form.OBJECT_COMPARE,20],
		["sequence","数序与相邻数",Form.SEQUENCE | Form.NEIGHBOR,25], ["combine","5以内实物合并",Form.COMBINE,15],
		["remove","5以内实物减少",Form.REMOVE,10], ["pattern","图形规律",Form.PATTERN,10],
	], [
		["add","10以内加法",Form.ADD_RESULT,15], ["subtract","10以内减法",Form.SUB_RESULT,15],
		["part_whole","树状分与合",Form.PART_WHOLE,30],
		["unknown","加减缺项",Form.ADD_FIRST | Form.ADD_SECOND | Form.SUB_FIRST | Form.SUB_SECOND,15],
		["compare","数字与算式比较",Form.COMPARE | Form.EXPRESSION_COMPARE,10],
		["sequence","相邻数与顺倒序",Form.SEQUENCE | Form.NEIGHBOR,10],
		["pattern","图形规律",Form.PATTERN,5], ["extend20","20以内加减拓展",Form.EXTEND20,0],
	],
]

var _recent: Array = [[], [], []]
var _answer_slots: Array = [[], [], []]


static func menu(level: int) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for item: Array in GRADES[clampi(level, 0, 2)]:
		entries.append({"key":item[0], "label":item[1], "mask":item[2], "weight":item[3]})
	return entries


static func default_mask(level: int) -> int:
	var mask := 0
	for item: Array in GRADES[clampi(level, 0, 2)]:
		if item[3] > 0:
			mask |= int(item[2])
	return mask


static func available_mask(level: int) -> int:
	var mask := 0
	for item: Array in GRADES[clampi(level, 0, 2)]:
		mask |= int(item[2])
	return mask


func make_question(difficulty: int, form_mask: int = 0) -> Dictionary:
	var level := clampi(difficulty, 0, 2)
	var allowed := form_mask & available_mask(level)
	if allowed == 0:
		allowed = default_mask(level)
	var families: Array = []
	var weights: Array[int] = []
	var total := 0
	for family: Array in GRADES[level]:
		if int(family[2]) & allowed:
			families.append(family)
			var weight: int = family[3] if family[3] > 0 else OPTIONAL_WEIGHT
			weights.append(weight)
			total += weight
	var roll := randi_range(0, total - 1)
	var chosen_index := 0
	while roll >= weights[chosen_index]:
		roll -= weights[chosen_index]
		chosen_index += 1
	var chosen: Array = families.pop_at(chosen_index)
	families.shuffle()
	families.push_front(chosen)
	var recent: Array = _recent[level]
	var oldest := recent.size()
	var best := {}
	# Use another permitted family if a narrow pool (e.g. five digits) is exhausted.
	# With just that small pool selected, the least recently seen candidate wins.
	for family: Array in families:
		var forms: Array = []
		for bit: int in FORM_LABELS:
			if bit & allowed & int(family[2]):
				forms.append(bit)
		for attempt in 32:
			var form: int = forms.pick_random()
			var q := _generate(level, form)
			q.form = form
			q.family = family[0]
			# A numeral shown with shape-group answers is a different task to copying a digit.
			q.signature = q.kind + "|" + JSON.stringify(q.draw)
			var seen := recent.find(q.signature)
			if seen < oldest:
				oldest = seen
				best = q
			if oldest == -1:
				break
		if oldest == -1:
			break
	recent.erase(best.signature)
	recent.append(best.signature)
	if recent.size() > RECENT_LIMIT:
		recent.pop_front()
	# Shuffle both distractors and the correct position. Every complete block
	# of three questions uses each position once, even with a fixed teacher mask.
	var slots: Array = _answer_slots[level]
	if slots.is_empty():
		slots.append_array([0, 1, 2])
		slots.shuffle()
	var options: Array[int] = []
	options.assign(best.choice_graphics.keys())
	options.erase(best.correct)
	options.shuffle()
	options.insert(slots.pop_back(), best.correct)
	best.answers = options
	return best


func _generate(level: int, form: int) -> Dictionary:
	match form:
		Form.COUNT, Form.NUM_TO_GROUP, Form.MATCH:
			return Templates.quantity(form == Form.COUNT, form == Form.MATCH, MAX_VALUES[level])
		Form.MATCH_SHAPE: return Templates.shape_match()
		Form.PATTERN: return Templates.pattern(level)
		Form.COMPARE: return Templates.compare_numbers(MAX_VALUES[level], false)
		Form.EXPRESSION_COMPARE: return Templates.compare_numbers(10, true)
		Form.OBJECT_COMPARE: return Templates.compare_objects(level)
		Form.SEQUENCE, Form.NEIGHBOR: return Templates.sequence(form == Form.NEIGHBOR, level)
		Form.COMBINE, Form.REMOVE: return Templates.object_arithmetic(form == Form.COMBINE)
		Form.PART_WHOLE: return Templates.part_whole()
		Form.EXTEND20: return Templates.equation(randi_range(0,1) == 1, 2, true)
	var add := form in [Form.ADD_RESULT, Form.ADD_FIRST, Form.ADD_SECOND]
	var hole := 2
	if form in [Form.ADD_FIRST, Form.SUB_FIRST]:
		hole = 0
	elif form in [Form.ADD_SECOND, Form.SUB_SECOND]:
		hole = 1
	return Templates.equation(add, hole, false)
