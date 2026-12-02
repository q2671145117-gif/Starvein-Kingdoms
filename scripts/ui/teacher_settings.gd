extends Control


const POPULATION_OPTIONS := [20, 30, 40]
const COLLECTION_OPTIONS := [5, 8, 10]
const WARMUPS := [0, 15, 30, 45, 60]
const CUSTOM_ID := 121
const Preset := GameSettings.Rules.AssistPreset
const Bank := preload("res://scripts/math/question_bank.gd")
const MenuIcon := preload("res://resources/ui/formal_icon.gd")
const AGE_BADGES: Array[Texture2D] = [
	preload("res://starvein-ui/stage5_badges/age_junior.png"),
	preload("res://starvein-ui/stage5_badges/age_middle.png"),
	preload("res://starvein-ui/stage5_badges/age_senior.png"),
]
const AI_BADGES: Array[Texture2D] = [
	preload("res://starvein-ui/stage5_badges/difficulty_easy.png"),
	preload("res://starvein-ui/stage5_badges/difficulty_normal.png"),
	preload("res://starvein-ui/stage5_badges/difficulty_hard.png"),
]
var _editing_preset := Preset.STANDARD
var _drafts: Dictionary = {}
var _form_level := -1
var _form_mask := 0
var _checks: Dictionary[int, CheckBox] = {}
var _audio_draft: Dictionary
@onready var _combat_text: OptionButton = %CombatTextMode


func _ready() -> void:
	for tab: Button in [%LessonTab, %MatchTab, %FormsTab]:
		tab.pressed.connect(_show_section)
	for label in ["关闭", "简洁", "完整"]:
		_combat_text.add_item(label)
	_add_badged_options(%Math, ["小班", "中班", "大班"], AGE_BADGES)
	%Math.item_selected.connect(_change_class)
	%ClassDefaults.pressed.connect(func(): _change_class(%Math.selected))
	_add_badged_options(%AI, ["简单", "普通", "困难"], AI_BADGES)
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
	_audio_draft = GameSettings.audio_preferences()
	%AudioSettings.pressed.connect(_open_audio)
	%AudioDialog.accepted.connect(_keep_audio_draft)
	%AudioDialog.dismissed.connect(_close_audio)
	InputRouter.back_requested.connect(_back)
	%Math.grab_focus()


func _show_section() -> void:
	%LessonPage.visible = %LessonTab.button_pressed
	%MatchPage.visible = %MatchTab.button_pressed
	%FormsPanel.visible = %FormsTab.button_pressed


func _add_badged_options(field: OptionButton, labels: Array, badges: Array[Texture2D]) -> void:
	for index in labels.size():
		var icon := MenuIcon.new()
		icon.artwork = badges[index]
		icon.display_size = Vector2i(49, 49)
		field.add_icon_item(icon, labels[index])


func _fill_form(values: Dictionary) -> void:
	%Math.select(values.math_level)
	_show_forms(values.math_level, values.question_forms)
	%AI.select(values.ai_level)
	var limit: int = values.army_limit
	%CustomPopulation.value = limit
	%Population.select(%Population.get_item_index(limit if limit in POPULATION_OPTIONS else CUSTOM_ID))
	_population_selected(%Population.selected)
	%Hints.button_pressed = values.hints_enabled
	%Evolution.button_pressed = values.evolution_enabled
	%Defense.button_pressed = values.castle_defense_enabled
	%Guide.button_pressed = values.guide_enabled
	%TeachingStats.button_pressed = values.show_teaching_stats
	_combat_text.select(values.combat_text_mode)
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


func _change_class(level: int) -> void:
	_show_forms(level, 0)


func _show_forms(level: int, mask: int) -> void:
	_form_level = level
	_form_mask = mask & Bank.available_mask(level)
	for button: CheckBox in _checks.values():
		button.get_parent().remove_child(button)
		button.queue_free()
	_checks.clear()
	%FormTitle.text = %Math.get_item_text(level) + "题型"
	for entry in Bank.menu(level):
		var button := CheckBox.new()
		button.name = "Form_" + str(entry.key)
		button.text = entry.label
		button.accessibility_name = entry.label
		button.custom_minimum_size = Vector2(238, 70)
		button.add_theme_font_size_override("font_size", 26)
		_checks[entry.mask] = button
		var group: GridContainer = %CoreForms if entry.weight > 0 else %ExtendedForms
		group.add_child(button)
		button.toggled.connect(_toggle_form.bind(entry.mask))
	%ExtensionLabel.visible = %ExtendedForms.get_child_count() > 0
	_sync_form_checks()


func _toggle_form(enabled: bool, group: int) -> void:
	var selected := _form_mask if _form_mask else Bank.default_mask(_form_level)
	var updated := selected | group if enabled else selected & ~group
	if updated == 0:
		_sync_form_checks()
		%FormStatus.text = "至少保留一类题型"
		return
	_form_mask = 0 if updated == Bank.default_mask(_form_level) else updated
	_sync_form_checks()


func _sync_form_checks() -> void:
	var selected := _form_mask if _form_mask else Bank.default_mask(_form_level)
	var count := 0
	var partial := false
	for group: int in _checks:
		var button := _checks[group]
		var bits := selected & group
		button.set_pressed_no_signal(bits != 0)
		# Resource presets may include just one of the six equation templates.
		if bits != 0 and bits != group:
			partial = true
			button.text = button.accessibility_name + " *"
		else:
			button.text = button.accessibility_name
		if bits != 0:
			count += 1
	%FormStatus.text = ("本班默认" if _form_mask == 0 else "自选题型") + " · 已选 %d 类" % count
	if partial:
		%FormStatus.text += "  * 部分子题型"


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
	if not %CustomSeconds.visible:
		%CustomSeconds.value = %Preparation.get_selected_id()
	elif %CustomSeconds.is_visible_in_tree():
		%CustomSeconds.get_line_edit().grab_focus()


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
		"question_forms": _form_mask if _form_level == %Math.selected else 0,
		"ai_level": %AI.selected,
		"army_limit": limit,
		"hints_enabled": %Hints.button_pressed,
		"evolution_enabled": %Evolution.button_pressed,
		"guide_enabled": %Guide.button_pressed,
		"show_teaching_stats": %TeachingStats.button_pressed,
		"combat_text_mode": _combat_text.selected,
		"first_error_lock_seconds": %WrongLock.value,
		"answer_reveal_seconds": %Reveal.value,
	}


func _save(path: String = GameSettings.FILE) -> void:
	_drafts[_editing_preset] = _form_values()
	if GameSettings.save_profiles(_editing_preset, _drafts, path, _audio_draft) == OK:
		_back()
	else:
		%Error.text = "设置暂时无法保存，请重试。"


func _back() -> void:
	if %AudioDialog.visible:
		%AudioDialog.cancel()
		return
	var tree := get_tree()
	var return_to_main: bool = tree.get_meta(&"settings_from_main", false)
	if tree.has_meta(&"settings_from_main"):
		tree.remove_meta(&"settings_from_main")
	tree.change_scene_to_file("res://scenes/ui/main_menu.tscn" if return_to_main else "res://scenes/ui/mode_select.tscn")


func _open_audio() -> void:
	focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	%AudioDialog.open(_audio_draft)


func _keep_audio_draft(preferences: Dictionary) -> void:
	_audio_draft = preferences


func _close_audio() -> void:
	focus_behavior_recursive = FOCUS_BEHAVIOR_INHERITED
	%AudioSettings.grab_focus()


func _exit_tree() -> void:
	GameSettings.preview_audio_preferences(GameSettings.audio_preferences())
