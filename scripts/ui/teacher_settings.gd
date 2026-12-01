extends Control


const POPULATION_OPTIONS := [20, 30, 40]
const COLLECTION_OPTIONS := [5, 8, 10]
const WARMUPS := [0, 15, 30, 45, 60]
const CUSTOM_ID := 121
const Preset := GameSettings.Rules.AssistPreset
var _editing_preset := Preset.STANDARD
var _drafts: Dictionary = {}


func _ready() -> void:
	for label in ["小班", "中班", "大班"]:
		%Math.add_item(label)
	for label in ["简单", "普通", "困难"]:
		%AI.add_item(label)
	for limit in POPULATION_OPTIONS:
		%Population.add_item(str(limit), limit)
	%Population.add_item("自定义", CUSTOM_ID)
	%Population.item_selected.connect(_population_selected)
	%Economy.text = "开局 %d · 首答正确 +%d" % [GameSettings.Rules.INITIAL_CRYSTALS, GameSettings.Rules.FIRST_ANSWER_CRYSTALS]
	for seconds in COLLECTION_OPTIONS:
		%Collection.add_item("%d 秒" % seconds, seconds)
	%Collection.add_item("自定义", CUSTOM_ID)
	%CustomCollection.min_value = GameSettings.Rules.MIN_COLLECTION_SECONDS
	%CustomCollection.max_value = GameSettings.Rules.MAX_COLLECTION_SECONDS
	%Collection.item_selected.connect(_collection_selected)
	for seconds in WARMUPS:
		%Preparation.add_item("%d 秒" % seconds, seconds)
	%Preparation.add_item("自定义", CUSTOM_ID)
	%Preparation.item_selected.connect(_preparation_selected)
	_editing_preset = Preset.PRESCHOOL if GameSettings.battle_rules.is_preschool() else Preset.STANDARD
	%Preschool.set_pressed_no_signal(_editing_preset == Preset.PRESCHOOL)
	%Preschool.toggled.connect(_switch_preset)
	_fill_form(GameSettings.profile_values(_editing_preset))
	%Defaults.pressed.connect(_restore_defaults)
	%Save.pressed.connect(_save)
	%Cancel.pressed.connect(_back)
	InputRouter.back_requested.connect(_back)
	%Math.grab_focus()


func _fill_form(values: Dictionary) -> void:
	%Math.select(values.math_level)
	%AI.select(values.ai_level)
	var limit: int = values.army_limit
	%CustomPopulation.value = limit
	%Population.select(%Population.get_item_index(limit if limit in POPULATION_OPTIONS else CUSTOM_ID))
	_population_selected(%Population.selected)
	%Hints.button_pressed = values.hints_enabled
	%Voice.button_pressed = values.voice_enabled
	%Evolution.button_pressed = values.evolution_enabled
	%Defense.button_pressed = values.castle_defense_enabled
	%AutoDefault.button_pressed = values.auto_summon_default
	%Guide.button_pressed = values.guide_enabled
	%TeachingStats.button_pressed = values.show_teaching_stats
	%WrongLock.value = values.first_error_lock_seconds
	%Reveal.value = values.answer_reveal_seconds
	var collection: float = values.collection_seconds
	%CustomCollection.value = collection
	var option := int(collection)
	if option not in COLLECTION_OPTIONS or collection != float(option):
		option = CUSTOM_ID
	%Collection.select(%Collection.get_item_index(option))
	_collection_selected(%Collection.selected)
	var seconds: int = values.preparation_seconds
	%CustomSeconds.value = seconds
	%Preparation.select(%Preparation.get_item_index(seconds if WARMUPS.has(seconds) else CUSTOM_ID))
	_preparation_selected(%Preparation.selected)


func _population_selected(_index: int) -> void:
	%CustomPopulation.visible = %Population.get_selected_id() == CUSTOM_ID
	if not %CustomPopulation.visible:
		%CustomPopulation.value = %Population.get_selected_id()


func _collection_selected(_index: int) -> void:
	%CustomCollection.visible = %Collection.get_selected_id() == CUSTOM_ID
	if not %CustomCollection.visible:
		%CustomCollection.value = %Collection.get_selected_id()


func _preparation_selected(_index: int) -> void:
	%CustomSeconds.visible = %Preparation.get_selected_id() == CUSTOM_ID
	if %CustomSeconds.visible:
		%CustomSeconds.get_line_edit().grab_focus()
	else:
		%CustomSeconds.value = %Preparation.get_selected_id()


func _restore_defaults() -> void:
	_fill_form(GameSettings.default_profile_values(_editing_preset))


func _switch_preset(enabled: bool) -> void:
	_drafts[_editing_preset] = _form_values()
	_editing_preset = Preset.PRESCHOOL if enabled else Preset.STANDARD
	_fill_form(_drafts.get(_editing_preset, GameSettings.profile_values(_editing_preset)))


func _form_values() -> Dictionary:
	var limit: int = %Population.get_selected_id()
	if limit == CUSTOM_ID:
		if %CustomPopulation.get_line_edit().has_focus():
			%CustomPopulation.apply()
		limit = int(%CustomPopulation.value)
	var seconds: int = %Preparation.get_selected_id()
	if seconds == CUSTOM_ID:
		%CustomSeconds.apply()
		seconds = int(%CustomSeconds.value)
	for field: SpinBox in [%WrongLock, %Reveal, %CustomCollection]:
		if field.get_line_edit().has_focus():
			field.apply()
	return {
		"collection_seconds": %CustomCollection.value,
		"preparation_seconds": seconds,
		"castle_defense_enabled": %Defense.button_pressed,
		"math_level": %Math.selected,
		"ai_level": %AI.selected,
		"army_limit": limit,
		"hints_enabled": %Hints.button_pressed,
		"voice_enabled": %Voice.button_pressed,
		"evolution_enabled": %Evolution.button_pressed,
		"auto_summon_default": %AutoDefault.button_pressed,
		"guide_enabled": %Guide.button_pressed,
		"show_teaching_stats": %TeachingStats.button_pressed,
		"first_error_lock_seconds": %WrongLock.value,
		"answer_reveal_seconds": %Reveal.value,
	}


func _save(path: String = GameSettings.FILE) -> void:
	_drafts[_editing_preset] = _form_values()
	if GameSettings.save_profiles(_editing_preset, _drafts, path) == OK:
		_back()
	else:
		%Error.text = "设置暂时无法保存，请重试。"


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mode_select.tscn")
