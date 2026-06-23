extends CanvasLayer

const SoulDropSpawner := preload("res://scripts/level/soul_drop_spawner.gd")

signal restart_requested
signal pause_requested
signal resume_requested
signal main_menu_requested
signal save_point_restore_requested
signal save_point_save_requested
signal save_point_teleport_requested(save_point_id: String)

@onready var hp_bar: ProgressBar = $Root/HPBar
@onready var mp_bar: ProgressBar = $Root/MPBar
@onready var sp_bar: ProgressBar = $Root/SPBar
@onready var hp_label: Label = $Root/HPLabel
@onready var mp_label: Label = $Root/MPLabel
@onready var sp_label: Label = $Root/SPLabel
@onready var stats_text: Label = $Root/StatsPanel/StatsText
@onready var message_label: Label = $Root/MessageLabel
@onready var guide_text: Label = $Root/GuidePanel/GuideText
@onready var reward_panel: Panel = $Root/RewardPanel
@onready var reward_title: Label = $Root/RewardPanel/RewardTitle
@onready var reward_details: Label = $Root/RewardPanel/RewardDetails
@onready var restart_button: Button = $Root/RestartButton
@onready var pause_button: Button = $Root/PauseButton
@onready var pause_overlay: Control = $Root/PauseOverlay
@onready var resume_button: Button = $Root/PauseOverlay/MenuPanel/ResumeButton
@onready var menu_restart_button: Button = $Root/PauseOverlay/MenuPanel/MenuRestartButton
@onready var kill_room_enemies_button: Button = $Root/PauseOverlay/MenuPanel/KillRoomEnemiesButton
@onready var pause_main_menu_button: Button = $Root/PauseOverlay/MenuPanel/PauseMainMenuButton
@onready var quick_item_display: Control = $Root/QuickItemDisplay
@onready var inventory_overlay: Control = $Root/InventoryOverlay
@onready var item_tab_button: Button = $Root/InventoryOverlay/MenuPanel/ItemTabButton
@onready var skill_tab_button: Button = $Root/InventoryOverlay/MenuPanel/SkillTabButton
@onready var style_tab_button: Button = $Root/InventoryOverlay/MenuPanel/StyleTabButton
@onready var inventory_close_button: Button = $Root/InventoryOverlay/MenuPanel/CloseButton
@onready var items_page: Control = $Root/InventoryOverlay/MenuPanel/ItemsPage
@onready var hotbar_slots_container: Control = $Root/InventoryOverlay/MenuPanel/ItemsPage/HotbarSlots
@onready var backpack_grid: Control = $Root/InventoryOverlay/MenuPanel/ItemsPage/BackpackGrid
@onready var item_hint: Label = $Root/InventoryOverlay/MenuPanel/ItemsPage/ItemHint
@onready var skills_page: Control = $Root/InventoryOverlay/MenuPanel/SkillsPage
@onready var skill_current_label: Label = $Root/InventoryOverlay/MenuPanel/SkillsPage/SkillCurrentLabel
@onready var magic_bolt_button: Button = $Root/InventoryOverlay/MenuPanel/SkillsPage/MagicBoltButton
@onready var toad_burst_button: Button = $Root/InventoryOverlay/MenuPanel/SkillsPage/ToadBurstButton
@onready var style_page: Control = $Root/InventoryOverlay/MenuPanel/StylePage
@onready var style_current_label: Label = $Root/InventoryOverlay/MenuPanel/StylePage/StyleCurrentLabel
@onready var short_sword_button: Button = $Root/InventoryOverlay/MenuPanel/StylePage/ShortSwordButton
@onready var greatsword_button: Button = $Root/InventoryOverlay/MenuPanel/StylePage/GreatswordButton
@onready var style_description_label: Label = $Root/InventoryOverlay/MenuPanel/StylePage/StyleDescriptionLabel
@onready var failure_panel: Panel = $Root/FailurePanel
@onready var failure_label: Label = $Root/FailurePanel/FailureLabel
@onready var retry_button: Button = $Root/FailurePanel/RetryButton
@onready var failure_main_menu_button: Button = $Root/FailurePanel/FailureMainMenuButton
@onready var completion_panel: Panel = $Root/CompletionPanel
@onready var completion_label: Label = $Root/CompletionPanel/CompletionLabel
@onready var main_menu_button: Button = $Root/CompletionPanel/MainMenuButton

var _message_timer: float = 0.0
var _reward_timer: float = 0.0
var _bound_player: Node2D = null
var _bound_stats: CombatStats = null
var _selected_backpack_slot: int = -1
var _backpack_buttons: Array[Button] = []
var _hotbar_buttons: Array[Button] = []
var _quick_item_buttons: Array[Button] = []
var _map_overlay: Control = null
var _map_room_boxes: Dictionary = {}
var _map_room_labels: Dictionary = {}
var _map_connection_lines: Dictionary = {}
var _map_connection_labels: Dictionary = {}
var _map_fallen_souls_marker: Label = null
var _save_point_overlay: Control = null
var _save_point_title_label: Label = null
var _save_point_hint_label: Label = null
var _save_destination_buttons: Array[Button] = []
var _save_point_destinations: Array[Dictionary] = []
var _attribute_overlay: Control = null
var _attribute_rows: Dictionary = {}
var _attribute_summary_label: Label = null

var _level_up_overlay: Control = null
var _lu_souls_label: Label = null
var _lu_cost_label: Label = null
var _lu_stat_labels: Dictionary = {}
var _lu_derived_labels: Dictionary = {}
var _lu_pending_stats: Dictionary = {}
var _lu_pending_level: int = 0
var _lu_total_cost: int = 0
var _lu_hint_label: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_input_actions()
	message_label.visible = false
	reward_panel.visible = false
	pause_overlay.visible = false
	inventory_overlay.visible = false
	failure_panel.visible = false
	completion_panel.visible = false
	_build_inventory_buttons()
	_build_quick_item_display()
	_build_map_overlay()
	_build_save_point_overlay()
	_build_attribute_overlay()
	_build_level_up_overlay()
	restart_button.pressed.connect(_on_restart_button_pressed)
	pause_button.pressed.connect(_on_pause_button_pressed)
	item_tab_button.pressed.connect(_on_item_tab_button_pressed)
	skill_tab_button.pressed.connect(_on_skill_tab_button_pressed)
	style_tab_button.pressed.connect(_on_style_tab_button_pressed)
	inventory_close_button.pressed.connect(_close_inventory_menu)
	magic_bolt_button.pressed.connect(_on_magic_bolt_button_pressed)
	toad_burst_button.pressed.connect(_on_toad_burst_button_pressed)
	short_sword_button.pressed.connect(_on_short_sword_button_pressed)
	greatsword_button.pressed.connect(_on_greatsword_button_pressed)
	resume_button.pressed.connect(_on_resume_button_pressed)
	menu_restart_button.pressed.connect(_on_restart_button_pressed)
	kill_room_enemies_button.pressed.connect(_on_kill_room_enemies_button_pressed)
	pause_main_menu_button.pressed.connect(_on_main_menu_button_pressed)
	retry_button.pressed.connect(_on_restart_button_pressed)
	failure_main_menu_button.pressed.connect(_on_main_menu_button_pressed)
	main_menu_button.pressed.connect(_on_main_menu_button_pressed)
	PlayerProgress.changed.connect(_on_player_progress_changed)
	_show_inventory_page("items")
	_update_skill_ui()
	_refresh_inventory_ui()
	set_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if _attribute_overlay != null and _attribute_overlay.visible:
		if event.is_action_pressed("pause") or event.is_action_pressed("inventory") or event.is_action_pressed("map") or event.is_action_pressed("attributes"):
			_close_attribute_overlay()
			get_viewport().set_input_as_handled()
		return
	if _save_point_overlay != null and _save_point_overlay.visible:
		if event.is_action_pressed("pause") or event.is_action_pressed("inventory") or event.is_action_pressed("map"):
			_close_save_point_menu()
			get_viewport().set_input_as_handled()
		return
	if _level_up_overlay != null and _level_up_overlay.visible:
		if event.is_action_pressed("pause") or event.is_action_pressed("inventory") or event.is_action_pressed("map"):
			_close_level_up_menu()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		_toggle_pause_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("map"):
		_toggle_map_overlay()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory"):
		_toggle_inventory_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("attributes"):
		_toggle_attribute_overlay()
		get_viewport().set_input_as_handled()
		return
	for index in range(4):
		if event.is_action_pressed("use_item_%d" % (index + 1)):
			_use_hotbar_item(index)
			get_viewport().set_input_as_handled()
			return


func bind_player(player) -> void:
	_bound_player = player as Node2D
	var stats = player.stats
	_bound_stats = stats
	stats.hp_changed.connect(_on_hp_changed)
	stats.mp_changed.connect(_on_mp_changed)
	stats.sp_changed.connect(_on_sp_changed)
	player.died.connect(_on_player_died)
	_on_hp_changed(stats.hp, stats.max_hp)
	_on_mp_changed(stats.mp, stats.max_mp)
	_on_sp_changed(stats.sp, stats.max_sp)
	refresh_stats_panel()
	_update_skill_ui()
	SoulDropSpawner.spawn_for_current_scene(get_tree().current_scene)


func show_message(text: String, duration: float = 2.0) -> void:
	message_label.text = text
	message_label.visible = text.length() > 0
	_message_timer = duration
	_update_process_state()


func show_reward_change(title: String, details: String, duration: float = 3.0) -> void:
	reward_title.text = title
	reward_details.text = details if details.length() > 0 else "Permanent attributes increased"
	reward_panel.visible = true
	_reward_timer = duration
	_update_process_state()


func show_progress_gain(result: Dictionary) -> void:
	var gained := int(result.get("gained", 0))
	if gained <= 0:
		return
	refresh_stats_panel()
	if bool(result.get("leveled_up", false)):
		show_reward_change("Level Up! Lv %d" % int(result.get("new_level", PlayerProgress.get_level())), String(result.get("summary", "")), 3.0)
	else:
		show_message("+%d Souls" % gained, 1.2)


func show_save_point_menu(save_point_name: String, destinations: Array[Dictionary]) -> void:
	if _save_point_overlay == null:
		return
	pause_overlay.visible = false
	inventory_overlay.visible = false
	_set_map_visible(false)
	_save_point_destinations = destinations.duplicate()
	_save_point_title_label.text = save_point_name
	_refresh_save_point_menu()
	_save_point_overlay.visible = true
	get_tree().paused = true


func show_completion(text: String = "Congratulations! Game Clear!") -> void:
	completion_label.text = text
	failure_panel.visible = false
	inventory_overlay.visible = false
	_close_attribute_overlay(false)
	_hide_save_point_menu_without_resume()
	_set_map_visible(false)
	completion_panel.visible = true


func show_failure(text: String = "You Died") -> void:
	if failure_panel.visible:
		failure_label.text = text
		return

	var dropped_souls := _drop_souls_on_failure()
	if dropped_souls > 0:
		failure_label.text = "%s\nDropped %d Souls" % [text, dropped_souls]
	else:
		failure_label.text = text
	message_label.visible = false
	reward_panel.visible = false
	pause_overlay.visible = false
	inventory_overlay.visible = false
	_close_attribute_overlay(false)
	_hide_save_point_menu_without_resume()
	_set_map_visible(false)
	completion_panel.visible = false
	failure_panel.visible = true
	get_tree().paused = true


func refresh_stats_panel() -> void:
	if _bound_stats == null:
		stats_text.text = "LV  1    Souls  0\nATK  0    DEF  0    SPD  0"
		return
	stats_text.text = "LV  %d    Souls  %s\nATK  %d    DEF  %d    SPD  %d" % [
		PlayerProgress.get_level(),
		PlayerProgress.get_souls_display(),
		_get_current_weapon_attack(),
		_bound_stats.defense,
		int(round(_bound_stats.move_speed)),
	]


func _get_current_weapon_attack() -> int:
	match PlayerProgress.get_selected_style_id():
		PlayerProgress.STYLE_GREATSWORD:
			return PlayerProgress.get_greatsword_attack(15)
		PlayerProgress.STYLE_SHORT_SWORD:
			return PlayerProgress.get_short_sword_attack(15)
		_:
			return _bound_stats.attack if _bound_stats != null else 0


func _process(delta: float) -> void:
	if _message_timer > 0.0:
		_message_timer -= delta
	if _message_timer <= 0.0:
		message_label.visible = false
	if _reward_timer > 0.0:
		_reward_timer -= delta
	if _reward_timer <= 0.0:
		reward_panel.visible = false
	_update_process_state()


func _on_hp_changed(current: int, maximum: int) -> void:
	hp_bar.max_value = maximum
	hp_bar.value = current
	hp_label.text = "HP  %d / %d" % [current, maximum]
	refresh_stats_panel()


func _on_mp_changed(current: int, maximum: int) -> void:
	mp_bar.max_value = maximum
	mp_bar.value = current
	mp_label.text = "MP  %d / %d" % [current, maximum]
	refresh_stats_panel()


func _on_sp_changed(current: int, maximum: int) -> void:
	sp_bar.max_value = maximum
	sp_bar.value = current
	sp_label.text = "SP  %d / %d" % [current, maximum]


func _on_player_died() -> void:
	show_failure("You Died")


func _drop_souls_on_failure() -> int:
	if _bound_player == null:
		return 0

	var current_scene := get_tree().current_scene
	var scene_path := ""
	var level_id := ""
	if current_scene != null:
		scene_path = String(current_scene.scene_file_path)
		level_id = String(current_scene.name)

	var drop_position := _bound_player.global_position
	if _bound_player.has_method("get_soul_drop_position"):
		var safe_position = _bound_player.call("get_soul_drop_position")
		if safe_position is Vector2:
			drop_position = safe_position
	return PlayerProgress.drop_souls_on_death(scene_path, level_id, drop_position)


func _on_restart_button_pressed() -> void:
	get_tree().paused = false
	pause_overlay.visible = false
	inventory_overlay.visible = false
	_close_attribute_overlay(false)
	_hide_save_point_menu_without_resume()
	_set_map_visible(false)
	completion_panel.visible = false
	failure_panel.visible = false
	reward_panel.visible = false
	restart_requested.emit()


func _on_pause_button_pressed() -> void:
	inventory_overlay.visible = false
	_close_attribute_overlay(false)
	_hide_save_point_menu_without_resume()
	_set_map_visible(false)
	_update_skill_ui()
	pause_overlay.visible = true
	pause_requested.emit()


func _toggle_pause_menu() -> void:
	if failure_panel.visible or completion_panel.visible:
		return
	if inventory_overlay.visible:
		_close_inventory_menu()
		return
	if pause_overlay.visible:
		_on_resume_button_pressed()
	else:
		_on_pause_button_pressed()


func _on_resume_button_pressed() -> void:
	get_tree().paused = false
	pause_overlay.visible = false
	resume_requested.emit()


func _on_kill_room_enemies_button_pressed() -> void:
	get_tree().paused = false
	pause_overlay.visible = false
	resume_requested.emit()
	var defeated_count := _kill_current_room_enemies()
	if defeated_count <= 0:
		show_message("No enemies in this room", 1.4)
	else:
		show_message("Test defeated %d enemies" % defeated_count, 1.4)


func _on_item_tab_button_pressed() -> void:
	_show_inventory_page("items")


func _on_skill_tab_button_pressed() -> void:
	_show_inventory_page("skills")


func _on_style_tab_button_pressed() -> void:
	_show_inventory_page("style")


func _on_magic_bolt_button_pressed() -> void:
	PlayerProgress.set_selected_skill(PlayerProgress.SKILL_MAGIC_BOLT)
	_update_skill_ui()


func _on_toad_burst_button_pressed() -> void:
	if PlayerProgress.set_selected_skill(PlayerProgress.SKILL_TOAD_BURST):
		_update_skill_ui()
	else:
		show_message("Defeat the boss to unlock Toad Burst", 1.6)


func _on_short_sword_button_pressed() -> void:
	PlayerProgress.set_selected_style(PlayerProgress.STYLE_SHORT_SWORD)
	_update_skill_ui()


func _on_greatsword_button_pressed() -> void:
	if PlayerProgress.set_selected_style(PlayerProgress.STYLE_GREATSWORD):
		_update_skill_ui()
	else:
		show_message("Find the Greatsword first", 1.6)


func _on_main_menu_button_pressed() -> void:
	get_tree().paused = false
	pause_overlay.visible = false
	inventory_overlay.visible = false
	_close_attribute_overlay(false)
	_hide_save_point_menu_without_resume()
	_set_map_visible(false)
	completion_panel.visible = false
	failure_panel.visible = false
	reward_panel.visible = false
	main_menu_requested.emit()


func _on_player_progress_changed() -> void:
	_update_skill_ui()
	_refresh_inventory_ui()
	_refresh_map_ui()
	if _attribute_overlay != null and _attribute_overlay.visible:
		_refresh_attribute_overlay()
	refresh_stats_panel()


func _update_process_state() -> void:
	set_process(_message_timer > 0.0 or _reward_timer > 0.0)


func _build_save_point_overlay() -> void:
	if _save_point_overlay != null:
		return
	_save_point_overlay = Control.new()
	_save_point_overlay.name = "SavePointOverlay"
	_save_point_overlay.visible = false
	_save_point_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_save_point_overlay.anchor_right = 1.0
	_save_point_overlay.anchor_bottom = 1.0
	$Root.add_child(_save_point_overlay)

	var dimmer := ColorRect.new()
	dimmer.name = "Dimmer"
	dimmer.anchor_right = 1.0
	dimmer.anchor_bottom = 1.0
	dimmer.color = Color(0.02, 0.03, 0.035, 0.45)
	_save_point_overlay.add_child(dimmer)

	var panel := Panel.new()
	panel.name = "MenuPanel"
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -220.0
	panel.offset_top = -168.0
	panel.offset_right = 220.0
	panel.offset_bottom = 168.0
	panel.add_theme_stylebox_override("panel", _create_map_stylebox(Color(0.045, 0.075, 0.085, 0.94), Color(0.72, 0.86, 0.92, 0.2), 5))
	_save_point_overlay.add_child(panel)

	_save_point_title_label = _create_save_menu_label(panel, "Save Point", Rect2(20.0, 16.0, 400.0, 28.0), 20, Color(0.94, 0.98, 1.0, 1.0))
	_save_point_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_point_hint_label = _create_save_menu_label(panel, "", Rect2(28.0, 52.0, 384.0, 22.0), 12, Color(0.78, 0.9, 0.95, 1.0))
	_save_point_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var restore_button := _create_inventory_button(panel, Rect2(44.0, 86.0, 156.0, 34.0), 14)
	restore_button.text = "Recover"
	restore_button.pressed.connect(_on_save_point_restore_button_pressed)

	var save_button := _create_inventory_button(panel, Rect2(240.0, 86.0, 156.0, 34.0), 14)
	save_button.text = "Save"
	save_button.pressed.connect(_on_save_point_save_button_pressed)

	var level_up_button := _create_inventory_button(panel, Rect2(140.0, 126.0, 160.0, 30.0), 14)
	level_up_button.text = "Level Up"
	level_up_button.pressed.connect(_on_save_point_level_up_button_pressed)

	for index in range(4):
		var button := _create_inventory_button(panel, Rect2(44.0, 160.0 + 36.0 * index, 352.0, 30.0), 13)
		button.pressed.connect(_on_save_destination_button_pressed.bind(index))
		_save_destination_buttons.append(button)

	var close_button := _create_inventory_button(panel, Rect2(140.0, 310.0, 160.0, 30.0), 13)
	close_button.text = "Close"
	close_button.pressed.connect(_close_save_point_menu)


func _create_save_menu_label(parent: Control, text: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.offset_left = rect.position.x
	label.offset_top = rect.position.y
	label.offset_right = rect.position.x + rect.size.x
	label.offset_bottom = rect.position.y + rect.size.y
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.text = text
	parent.add_child(label)
	return label


func _refresh_save_point_menu() -> void:
	var destination_count := _save_point_destinations.size()
	if destination_count <= 0:
		_save_point_hint_label.text = "No linked save points discovered yet."
	else:
		_save_point_hint_label.text = "Teleport to a discovered save point."
	for index in range(_save_destination_buttons.size()):
		var button := _save_destination_buttons[index]
		var has_destination := index < destination_count
		button.visible = has_destination
		button.disabled = not has_destination
		if has_destination:
			var destination := _save_point_destinations[index]
			button.text = "Teleport: %s" % String(destination.get("display_name", "Save Point"))


func _on_save_point_restore_button_pressed() -> void:
	_close_save_point_menu()
	save_point_restore_requested.emit()


func _on_save_point_save_button_pressed() -> void:
	_close_save_point_menu()
	save_point_save_requested.emit()


func _on_save_destination_button_pressed(index: int) -> void:
	if index < 0 or index >= _save_point_destinations.size():
		return
	var save_point_id := String(_save_point_destinations[index].get("id", ""))
	if save_point_id.is_empty():
		return
	_close_save_point_menu()
	save_point_teleport_requested.emit(save_point_id)


func _close_save_point_menu() -> void:
	_hide_save_point_menu_without_resume()
	get_tree().paused = false


func _hide_save_point_menu_without_resume() -> void:
	if _save_point_overlay != null:
		_save_point_overlay.visible = false


func _update_skill_ui() -> void:
	var selected_skill := PlayerProgress.get_selected_skill_id()
	var selected_name := PlayerProgress.get_skill_display_name(selected_skill)
	var burst_unlocked := PlayerProgress.has_skill(PlayerProgress.SKILL_TOAD_BURST)
	var selected_style := PlayerProgress.get_selected_style_id()
	var selected_style_name := PlayerProgress.get_style_display_name(selected_style)
	var greatsword_unlocked := PlayerProgress.has_style(PlayerProgress.STYLE_GREATSWORD)
	var active_k_name := _get_active_k_skill_name(selected_style, selected_skill, selected_name)
	var default_skill_button_name := _get_default_skill_button_name(selected_style)

	var attack_text := "J Heavy Combo" if selected_style == PlayerProgress.STYLE_GREATSWORD else "J Combo"
	guide_text.text = "Move  A/D or Arrows\nJump  Space    Interact E\nStyle  %s\n%s    K %s\nDodge L    Pause Esc\nMenu I    Map M    Stats P\nItems 1-4" % [selected_style_name, attack_text, active_k_name]

	skill_current_label.text = "K Skill: %s" % active_k_name
	magic_bolt_button.text = default_skill_button_name if selected_skill != PlayerProgress.SKILL_MAGIC_BOLT else "> %s" % default_skill_button_name
	toad_burst_button.disabled = not burst_unlocked
	if burst_unlocked:
		toad_burst_button.text = "Toad Burst" if selected_skill != PlayerProgress.SKILL_TOAD_BURST else "> Toad Burst"
	else:
		toad_burst_button.text = "Toad Burst (Locked)"

	style_current_label.text = "Current: %s" % selected_style_name
	short_sword_button.text = "Short Sword" if selected_style != PlayerProgress.STYLE_SHORT_SWORD else "> Short Sword"
	greatsword_button.disabled = not greatsword_unlocked
	if greatsword_unlocked:
		greatsword_button.text = "Greatsword" if selected_style != PlayerProgress.STYLE_GREATSWORD else "> Greatsword"
	else:
		greatsword_button.text = "Greatsword (Locked)"

	if not greatsword_unlocked:
		style_description_label.text = "Find the Greatsword in the second area to unlock this style."
	elif selected_style == PlayerProgress.STYLE_GREATSWORD:
		style_description_label.text = "Slow, wide swings. J is a two-hit heavy combo. K is Charge by default, or Toad Burst if selected."
	else:
		style_description_label.text = "Fast and flexible. J is a three-hit combo. K uses the selected MP skill."


func _get_active_k_skill_name(style_id: String, skill_id: String, skill_name: String) -> String:
	if style_id == PlayerProgress.STYLE_GREATSWORD and skill_id != PlayerProgress.SKILL_TOAD_BURST:
		return "Charge 10 MP"
	return skill_name


func _get_default_skill_button_name(style_id: String) -> String:
	if style_id == PlayerProgress.STYLE_GREATSWORD:
		return "Charge 10 MP"
	return "Magic Bolt"


func _toggle_map_overlay() -> void:
	if pause_overlay.visible or inventory_overlay.visible or (_attribute_overlay != null and _attribute_overlay.visible) or (_save_point_overlay != null and _save_point_overlay.visible) or failure_panel.visible or completion_panel.visible:
		return
	_set_map_visible(not (_map_overlay != null and _map_overlay.visible))


func _set_map_visible(is_visible: bool) -> void:
	if _map_overlay == null:
		return
	if is_visible:
		_refresh_map_ui()
	_map_overlay.visible = is_visible


func _build_map_overlay() -> void:
	if _map_overlay != null:
		return
	_map_overlay = Control.new()
	_map_overlay.name = "MapOverlay"
	_map_overlay.visible = false
	_map_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay.anchor_left = 0.5
	_map_overlay.anchor_top = 0.5
	_map_overlay.anchor_right = 0.5
	_map_overlay.anchor_bottom = 0.5
	_map_overlay.offset_left = -430.0
	_map_overlay.offset_top = -175.0
	_map_overlay.offset_right = 430.0
	_map_overlay.offset_bottom = 175.0
	$Root.add_child(_map_overlay)

	var panel := Panel.new()
	panel.name = "MapPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.add_theme_stylebox_override("panel", _create_map_stylebox(Color(0.04, 0.065, 0.075, 0.88), Color(0.72, 0.86, 0.92, 0.2), 5))
	_map_overlay.add_child(panel)

	_create_map_label(panel, "Map", Rect2(22.0, 14.0, 420.0, 28.0), 20, Color(0.94, 0.98, 1.0, 1.0))
	_create_map_label(panel, "M Close    Green paths are open, red paths are blocked.", Rect2(430.0, 18.0, 360.0, 24.0), 11, Color(0.78, 0.9, 0.95, 1.0))

	_add_map_connection(panel, "level_01_level_02", Rect2(132.0, 184.0, 78.0, 6.0), Rect2(134.0, 194.0, 82.0, 18.0))
	_add_map_connection(panel, "level_01_demo_hub", Rect2(82.0, 104.0, 6.0, 58.0), Rect2(96.0, 122.0, 92.0, 18.0))
	_add_map_connection(panel, "level_02_save", Rect2(314.0, 184.0, 58.0, 6.0), Rect2(300.0, 194.0, 94.0, 18.0))
	_add_map_connection(panel, "save_boss", Rect2(476.0, 184.0, 58.0, 6.0), Rect2(468.0, 194.0, 76.0, 18.0))
	_add_map_connection(panel, "boss_second_area", Rect2(580.0, 212.0, 6.0, 48.0), Rect2(594.0, 228.0, 96.0, 18.0))
	_add_map_connection(panel, "level_02_elite", Rect2(258.0, 112.0, 6.0, 56.0), Rect2(270.0, 124.0, 108.0, 18.0))
	_add_map_connection(panel, "elite_npc", Rect2(314.0, 78.0, 58.0, 6.0), Rect2(310.0, 88.0, 98.0, 18.0))
	_add_map_connection_segment(panel, "secret_boss_a", Rect2(476.0, 78.0, 84.0, 6.0))
	_add_map_connection(panel, "secret_boss_b", Rect2(560.0, 84.0, 6.0, 98.0), Rect2(572.0, 122.0, 76.0, 18.0))
	_add_map_connection(panel, "second_area_01_02", Rect2(494.0, 282.0, 40.0, 6.0), Rect2(492.0, 314.0, 78.0, 18.0))
	_add_map_connection(panel, "second_area_02_03", Rect2(350.0, 282.0, 40.0, 6.0), Rect2(348.0, 314.0, 78.0, 18.0))
	_add_map_connection(panel, "second_area_03_04", Rect2(206.0, 282.0, 40.0, 6.0), Rect2(204.0, 314.0, 78.0, 18.0))

	_add_map_room(panel, "level_01", "Area 1", Rect2(34.0, 162.0, 98.0, 50.0))
	_add_map_room(panel, "demo_hub", "Demo Hub", Rect2(34.0, 54.0, 104.0, 50.0))
	_add_map_room(panel, "level_02", "Area 2", Rect2(210.0, 162.0, 104.0, 50.0))
	_add_map_room(panel, "save_room", "Save", Rect2(372.0, 162.0, 104.0, 50.0))
	_add_map_room(panel, "level_03", "Boss", Rect2(534.0, 162.0, 98.0, 50.0))
	_add_map_room(panel, "second_area_04", "Area 2-4", Rect2(102.0, 260.0, 104.0, 50.0))
	_add_map_room(panel, "second_area_03", "Area 2-3", Rect2(246.0, 260.0, 104.0, 50.0))
	_add_map_room(panel, "second_area_02", "Area 2-2", Rect2(390.0, 260.0, 104.0, 50.0))
	_add_map_room(panel, "second_area_01", "Area 2-1", Rect2(534.0, 260.0, 104.0, 50.0))
	_add_map_room(panel, "elite_room", "Elite", Rect2(210.0, 54.0, 104.0, 50.0))
	_add_map_room(panel, "secret_room", "NPC", Rect2(372.0, 54.0, 104.0, 50.0))

	_map_fallen_souls_marker = _create_map_label(panel, "Lost Souls", Rect2(0.0, 0.0, 92.0, 18.0), 10, Color(1.0, 0.82, 0.28, 1.0))
	_map_fallen_souls_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_fallen_souls_marker.visible = false


func _add_map_room(parent: Control, room_id: String, display_name: String, rect: Rect2) -> void:
	var room_panel := Panel.new()
	room_panel.name = "%sRoom" % room_id
	room_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_panel.offset_left = rect.position.x
	room_panel.offset_top = rect.position.y
	room_panel.offset_right = rect.position.x + rect.size.x
	room_panel.offset_bottom = rect.position.y + rect.size.y
	parent.add_child(room_panel)

	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.offset_left = 6.0
	label.offset_top = 6.0
	label.offset_right = rect.size.x - 6.0
	label.offset_bottom = rect.size.y - 6.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.text = display_name
	room_panel.add_child(label)

	_map_room_boxes[room_id] = room_panel
	_map_room_labels[room_id] = label


func _add_map_connection(parent: Control, connection_id: String, line_rect: Rect2, label_rect: Rect2) -> void:
	_add_map_connection_segment(parent, connection_id, line_rect)
	var label := _create_map_label(parent, "Locked", label_rect, 10, Color(1.0, 0.72, 0.64, 1.0))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_connection_labels[connection_id] = label


func _add_map_connection_segment(parent: Control, connection_id: String, line_rect: Rect2) -> void:
	var line := ColorRect.new()
	line.name = "%sLine" % connection_id
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.offset_left = line_rect.position.x
	line.offset_top = line_rect.position.y
	line.offset_right = line_rect.position.x + line_rect.size.x
	line.offset_bottom = line_rect.position.y + line_rect.size.y
	parent.add_child(line)
	_map_connection_lines[connection_id] = line


func _create_map_label(parent: Control, text: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.offset_left = rect.position.x
	label.offset_top = rect.position.y
	label.offset_right = rect.position.x + rect.size.x
	label.offset_bottom = rect.position.y + rect.size.y
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	label.text = text
	parent.add_child(label)
	return label


func _refresh_map_ui() -> void:
	if _map_overlay == null:
		return
	var current_room_id := _get_current_map_room_id()
	for room_id in _map_room_boxes.keys():
		var room_panel := _map_room_boxes[room_id] as Panel
		var label := _map_room_labels[room_id] as Label
		var reachable := _is_map_room_reachable(room_id, current_room_id)
		var bg_color := Color(0.12, 0.2, 0.22, 0.95)
		var border_color := Color(0.58, 0.76, 0.82, 0.42)
		if room_id == current_room_id:
			bg_color = Color(0.12, 0.34, 0.48, 0.98)
			border_color = Color(0.62, 0.92, 1.0, 0.9)
		elif not reachable:
			bg_color = Color(0.07, 0.09, 0.1, 0.72)
			border_color = Color(0.45, 0.48, 0.48, 0.25)
		room_panel.add_theme_stylebox_override("panel", _create_map_stylebox(bg_color, border_color, 4))
		label.add_theme_color_override("font_color", Color(0.9, 0.98, 1.0, 1.0) if reachable else Color(0.56, 0.64, 0.66, 1.0))

	for connection_id in _map_connection_lines.keys():
		var status := _get_map_connection_status(connection_id)
		var is_open := bool(status.get("open", false))
		var line := _map_connection_lines[connection_id] as ColorRect
		line.color = Color(0.38, 0.95, 0.58, 0.86) if is_open else Color(0.9, 0.22, 0.18, 0.72)
		if _map_connection_labels.has(connection_id):
			var label := _map_connection_labels[connection_id] as Label
			label.text = String(status.get("text", "Locked"))
			label.add_theme_color_override("font_color", Color(0.62, 1.0, 0.72, 1.0) if is_open else Color(1.0, 0.72, 0.64, 1.0))
	_refresh_map_fallen_souls_marker()


func _get_current_map_room_id() -> String:
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return ""
	return _get_map_room_id_for_scene_path(String(current_scene.scene_file_path))


func _get_map_room_id_for_scene_path(scene_path: String) -> String:
	if scene_path.ends_with("Level01.tscn"):
		return "level_01"
	if scene_path.ends_with("DemoHub.tscn"):
		return "demo_hub"
	if scene_path.ends_with("Level02.tscn"):
		return "level_02"
	if scene_path.ends_with("SaveRoom.tscn"):
		return "save_room"
	if scene_path.ends_with("Level03.tscn"):
		return "level_03"
	if scene_path.ends_with("EliteRoom.tscn"):
		return "elite_room"
	if scene_path.ends_with("SecretRoom.tscn"):
		return "secret_room"
	if scene_path.ends_with("SecondArea01.tscn"):
		return "second_area_01"
	if scene_path.ends_with("SecondArea02.tscn"):
		return "second_area_02"
	if scene_path.ends_with("SecondArea03.tscn"):
		return "second_area_03"
	if scene_path.ends_with("SecondArea04.tscn"):
		return "second_area_04"
	return ""


func _refresh_map_fallen_souls_marker() -> void:
	if _map_fallen_souls_marker == null:
		return
	if not PlayerProgress.has_fallen_souls():
		_map_fallen_souls_marker.visible = false
		return
	var room_id := _get_map_room_id_for_scene_path(PlayerProgress.get_fallen_souls_scene_path())
	if room_id.is_empty() or not _map_room_boxes.has(room_id):
		_map_fallen_souls_marker.visible = false
		return

	var room_panel := _map_room_boxes[room_id] as Control
	var room_width := room_panel.offset_right - room_panel.offset_left
	var marker_width := 92.0
	_map_fallen_souls_marker.text = "Lost %d" % PlayerProgress.get_fallen_souls_amount()
	_map_fallen_souls_marker.offset_left = room_panel.offset_left + (room_width - marker_width) * 0.5
	_map_fallen_souls_marker.offset_top = room_panel.offset_bottom - 20.0
	_map_fallen_souls_marker.offset_right = _map_fallen_souls_marker.offset_left + marker_width
	_map_fallen_souls_marker.offset_bottom = _map_fallen_souls_marker.offset_top + 18.0
	_map_fallen_souls_marker.visible = true


func _is_map_room_reachable(room_id: String, current_room_id: String) -> bool:
	if room_id == current_room_id:
		return true
	var is_second_area_open := _is_second_area_open_or_current(current_room_id)
	match room_id:
		"level_01":
			return true
		"demo_hub":
			return PlayerProgress.is_world_flag_set(PlayerProgress.MOLE_PASS_FLAG) or current_room_id == "demo_hub"
		"level_02":
			return true
		"save_room":
			return PlayerProgress.is_level_cleared("level_01") or current_room_id in ["level_02", "save_room", "level_03"] or _is_second_area_room(current_room_id)
		"level_03":
			return PlayerProgress.is_level_cleared("level_02") or current_room_id in ["level_02", "save_room", "level_03"] or is_second_area_open
		"second_area_01", "second_area_02", "second_area_03", "second_area_04":
			return is_second_area_open
		"elite_room":
			return PlayerProgress.is_world_flag_set(PlayerProgress.LEVEL_02_SECRET_TELEPORTER_FLAG) or current_room_id in ["elite_room", "secret_room"]
		"secret_room":
			return PlayerProgress.is_world_flag_set(PlayerProgress.ELITE_ROOM_BIRD_DEFEATED_FLAG) or current_room_id == "secret_room"
		_:
			return false


func _get_map_connection_status(connection_id: String) -> Dictionary:
	var current_room_id := _get_current_map_room_id()
	var is_second_area_open := _is_second_area_open_or_current(current_room_id)
	match connection_id:
		"level_01_level_02":
			return {"open": true, "text": "Open"}
		"level_01_demo_hub":
			if PlayerProgress.is_world_flag_set(PlayerProgress.MOLE_PASS_FLAG) or current_room_id == "demo_hub":
				return {"open": true, "text": "City Pass"}
			return {"open": false, "text": "City Pass"}
		"level_02_save":
			if PlayerProgress.is_level_cleared("level_01") or current_room_id in ["level_02", "save_room", "level_03"] or _is_second_area_room(current_room_id):
				return {"open": true, "text": "Open"}
			return {"open": false, "text": "Reach Area 2"}
		"save_boss":
			if PlayerProgress.is_level_cleared("level_02") or current_room_id in ["level_02", "save_room", "level_03"] or _is_second_area_room(current_room_id):
				return {"open": true, "text": "Open"}
			return {"open": false, "text": "Reach Save"}
		"level_02_elite":
			if PlayerProgress.is_world_flag_set(PlayerProgress.LEVEL_02_SECRET_TELEPORTER_FLAG) or current_room_id in ["elite_room", "secret_room"]:
				return {"open": true, "text": "Open"}
			return {"open": false, "text": "Boss Sigil"}
		"elite_npc":
			if PlayerProgress.is_world_flag_set(PlayerProgress.ELITE_ROOM_BIRD_DEFEATED_FLAG) or current_room_id == "secret_room":
				return {"open": true, "text": "Open"}
			return {"open": false, "text": "Defeat Elite"}
		"secret_boss_a", "secret_boss_b":
			if PlayerProgress.is_world_flag_set(PlayerProgress.LEVEL_03_BOSS_LOOP_TELEPORTER_ACTIVE_FLAG):
				return {"open": true, "text": "Open"}
			if PlayerProgress.is_world_flag_set(PlayerProgress.SECRET_ROOM_BOSS_TELEPORTER_ACTIVE_FLAG) or _is_second_area_room(current_room_id):
				return {"open": true, "text": "NPC Link"}
			return {"open": false, "text": "Talk NPC"}
		"boss_second_area":
			if is_second_area_open:
				return {"open": true, "text": "Open"}
			return {"open": false, "text": "Talk NPC"}
		"second_area_01_02", "second_area_02_03", "second_area_03_04":
			if is_second_area_open:
				return {"open": true, "text": "Open"}
			return {"open": false, "text": "Locked"}
		_:
			return {"open": false, "text": "Locked"}


func _is_second_area_open_or_current(current_room_id: String) -> bool:
	return PlayerProgress.is_world_flag_set(PlayerProgress.SECRET_ROOM_BOSS_TELEPORTER_ACTIVE_FLAG) or _is_second_area_room(current_room_id)


func _is_second_area_room(room_id: String) -> bool:
	return room_id in ["second_area_01", "second_area_02", "second_area_03", "second_area_04"]


func _toggle_attribute_overlay() -> void:
	if failure_panel.visible or completion_panel.visible:
		return
	if _attribute_overlay != null and _attribute_overlay.visible:
		_close_attribute_overlay()
	else:
		_open_attribute_overlay()


func _open_attribute_overlay() -> void:
	if _attribute_overlay == null:
		return
	pause_overlay.visible = false
	inventory_overlay.visible = false
	_hide_save_point_menu_without_resume()
	_set_map_visible(false)
	_refresh_attribute_overlay()
	_attribute_overlay.visible = true
	get_tree().paused = true


func _close_attribute_overlay(resume_tree: bool = true) -> void:
	if _attribute_overlay == null:
		return
	_attribute_overlay.visible = false
	if resume_tree:
		get_tree().paused = false


func _build_attribute_overlay() -> void:
	if _attribute_overlay != null:
		return
	_attribute_overlay = Control.new()
	_attribute_overlay.name = "AttributeOverlay"
	_attribute_overlay.visible = false
	_attribute_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_attribute_overlay.anchor_right = 1.0
	_attribute_overlay.anchor_bottom = 1.0
	$Root.add_child(_attribute_overlay)

	var dimmer := ColorRect.new()
	dimmer.anchor_right = 1.0
	dimmer.anchor_bottom = 1.0
	dimmer.color = Color(0.02, 0.03, 0.035, 0.82)
	_attribute_overlay.add_child(dimmer)

	var panel := Panel.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -360.0
	panel.offset_top = -236.0
	panel.offset_right = 360.0
	panel.offset_bottom = 236.0
	panel.add_theme_stylebox_override("panel", _create_map_stylebox(Color(0.045, 0.075, 0.085, 0.94), Color(0.72, 0.86, 0.92, 0.2), 5))
	_attribute_overlay.add_child(panel)

	_create_map_label(panel, "Attributes", Rect2(22.0, 16.0, 300.0, 30.0), 22, Color(0.94, 0.98, 1.0, 1.0))
	_create_map_label(panel, "P Close    Level up at bonfires.", Rect2(374.0, 20.0, 320.0, 22.0), 12, Color(0.78, 0.9, 0.95, 1.0))
	_attribute_summary_label = _create_map_label(panel, "", Rect2(24.0, 54.0, 672.0, 44.0), 13, Color(0.9, 0.98, 1.0, 1.0))
	_attribute_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var stat_names: Array[String] = ["vig", "mnd", "end", "str_stat", "dex", "int_stat", "vit"]
	for index in range(stat_names.size()):
		var stat_id: String = stat_names[index]
		var y_pos := 112.0 + float(index) * 42.0
		var row_label := _create_map_label(panel, "", Rect2(34.0, y_pos, 650.0, 34.0), 13, Color(0.9, 0.98, 1.0, 1.0))
		row_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_attribute_rows[stat_id] = row_label


func _refresh_attribute_overlay() -> void:
	if _attribute_summary_label == null:
		return
	_attribute_summary_label.text = "LV %d    Souls %s    HP %d    MP %d    SP %d    DEF %d    SS ATK %d    GS ATK %d" % [
		PlayerProgress.get_level(),
		PlayerProgress.get_souls_display(),
		PlayerProgress.get_derived_max_hp(),
		PlayerProgress.get_derived_max_mp(),
		PlayerProgress.get_derived_max_sp(),
		PlayerProgress.get_derived_defense(),
		PlayerProgress.get_short_sword_attack(15),
		PlayerProgress.get_greatsword_attack(15),
	]

	var values := {
		"vig": PlayerProgress.vig,
		"mnd": PlayerProgress.mnd,
		"end": PlayerProgress.end,
		"str_stat": PlayerProgress.str_stat,
		"dex": PlayerProgress.dex,
		"int_stat": PlayerProgress.int_stat,
		"vit": PlayerProgress.vit,
	}
	for stat_id in _attribute_rows.keys():
		var label := _attribute_rows[stat_id] as Label
		label.text = "%s  %d    %s" % [
			_get_attribute_display_name(stat_id),
			int(values.get(stat_id, 0)),
			_get_attribute_description(stat_id),
		]


func _get_attribute_display_name(stat_id: String) -> String:
	match stat_id:
		"vig":
			return "Vigor"
		"mnd":
			return "Mind"
		"end":
			return "Endurance"
		"str_stat":
			return "Strength"
		"dex":
			return "Dexterity"
		"int_stat":
			return "Intelligence"
		"vit":
			return "Vitality"
		_:
			return "Unknown"


func _get_attribute_description(stat_id: String) -> String:
	match stat_id:
		"vig":
			return "Raises max HP."
		"mnd":
			return "Raises max MP for skills."
		"end":
			return "Raises max SP and contributes to defense."
		"str_stat":
			return "Raises Greatsword attack."
		"dex":
			return "Raises Short Sword attack."
		"int_stat":
			return "Reserved for magic scaling and future skill damage."
		"vit":
			return "Raises defense."
		_:
			return ""


func _create_map_stylebox(bg_color: Color, border_color: Color, radius: int) -> StyleBoxFlat:
	var stylebox := StyleBoxFlat.new()
	stylebox.bg_color = bg_color
	stylebox.border_width_left = 1
	stylebox.border_width_top = 1
	stylebox.border_width_right = 1
	stylebox.border_width_bottom = 1
	stylebox.border_color = border_color
	stylebox.corner_radius_top_left = radius
	stylebox.corner_radius_top_right = radius
	stylebox.corner_radius_bottom_right = radius
	stylebox.corner_radius_bottom_left = radius
	return stylebox


func _toggle_inventory_menu() -> void:
	if failure_panel.visible or completion_panel.visible:
		return
	if inventory_overlay.visible:
		_close_inventory_menu()
	else:
		_open_inventory_menu()


func _open_inventory_menu() -> void:
	pause_overlay.visible = false
	_close_attribute_overlay(false)
	_hide_save_point_menu_without_resume()
	_set_map_visible(false)
	inventory_overlay.visible = true
	_show_inventory_page("items")
	_update_skill_ui()
	_refresh_inventory_ui()
	get_tree().paused = true


func _close_inventory_menu() -> void:
	inventory_overlay.visible = false
	get_tree().paused = false


func _show_inventory_page(page: String) -> void:
	items_page.visible = page == "items"
	skills_page.visible = page == "skills"
	style_page.visible = page == "style"
	item_tab_button.text = "> Items" if page == "items" else "Items"
	skill_tab_button.text = "> Skills" if page == "skills" else "Skills"
	style_tab_button.text = "> Style" if page == "style" else "Style"


func _build_inventory_buttons() -> void:
	if not _backpack_buttons.is_empty():
		return
	for index in range(PlayerProgress.HOTBAR_SIZE):
		var button := _create_inventory_button(hotbar_slots_container, Rect2(100.0 * index, 0.0, 92.0, 34.0))
		button.pressed.connect(_on_hotbar_button_pressed.bind(index))
		_hotbar_buttons.append(button)

	for index in range(PlayerProgress.BACKPACK_SIZE):
		var column := index % 4
		var row := index / 4
		var button := _create_inventory_button(backpack_grid, Rect2(100.0 * column, 28.0 * row, 92.0, 24.0), 11)
		button.pressed.connect(_on_backpack_button_pressed.bind(index))
		_backpack_buttons.append(button)


func _build_quick_item_display() -> void:
	if not _quick_item_buttons.is_empty():
		return
	for index in range(PlayerProgress.HOTBAR_SIZE):
		var button := _create_inventory_button(
			quick_item_display,
			Rect2(8.0 + 80.0 * index, 6.0, 74.0, 30.0),
			10
		)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.tooltip_text = "Quick item %d" % (index + 1)
		_quick_item_buttons.append(button)


func _create_inventory_button(parent: Control, rect: Rect2, font_size: int = 12) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.offset_left = rect.position.x
	button.offset_top = rect.position.y
	button.offset_right = rect.position.x + rect.size.x
	button.offset_bottom = rect.position.y + rect.size.y
	button.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0, 1.0))
	button.add_theme_font_size_override("font_size", font_size)
	for style_name in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(style_name, restart_button.get_theme_stylebox(style_name))
	return button


func _on_backpack_button_pressed(index: int) -> void:
	var slot := PlayerProgress.get_backpack_slot(index)
	if String(slot.get("item_id", "")).is_empty() or int(slot.get("count", 0)) <= 0:
		_selected_backpack_slot = -1
	else:
		_selected_backpack_slot = index
	_refresh_inventory_ui()


func _on_hotbar_button_pressed(index: int) -> void:
	if index == PlayerProgress.HOTBAR_HP_INDEX or index == PlayerProgress.HOTBAR_MP_INDEX:
		show_message("Slots 1 and 2 are fixed flasks", 1.4)
		_refresh_inventory_ui()
		return
	if _selected_backpack_slot >= 0:
		if not PlayerProgress.assign_hotbar_slot(index, _selected_backpack_slot):
			show_message(_get_hotbar_restriction_message(index), 1.5)
	else:
		PlayerProgress.clear_hotbar_slot(index)
	_refresh_inventory_ui()


func _refresh_inventory_ui() -> void:
	for index in range(_backpack_buttons.size()):
		var slot := PlayerProgress.get_backpack_slot(index)
		var item_id := String(slot.get("item_id", ""))
		var count := int(slot.get("count", 0))
		var prefix := "> " if index == _selected_backpack_slot else ""
		if item_id.is_empty() or count <= 0:
			_backpack_buttons[index].text = "%s%02d Empty" % [prefix, index + 1]
		else:
			_backpack_buttons[index].text = "%s%s x%d" % [prefix, PlayerProgress.get_item_display_name(item_id), count]

	for index in range(_hotbar_buttons.size()):
		_hotbar_buttons[index].text = _get_hotbar_label(index, false)

	for index in range(_quick_item_buttons.size()):
		_quick_item_buttons[index].text = _get_hotbar_label(index, true)

	if _selected_backpack_slot >= 0:
		var selected_slot := PlayerProgress.get_backpack_slot(_selected_backpack_slot)
		var selected_item_id := String(selected_slot.get("item_id", ""))
		item_hint.text = "Selected: %s. Slots 3/4 can be assigned." % PlayerProgress.get_item_display_name(selected_item_id)
	else:
		item_hint.text = "Slots 1/2 are fixed flasks. Slots 3/4 are free."


func _get_hotbar_label(index: int, compact: bool) -> String:
	if index == PlayerProgress.HOTBAR_HP_INDEX:
		if compact:
			return "1 Life %s" % PlayerProgress.get_life_flask_display()
		return "1: Life Flask %s" % PlayerProgress.get_life_flask_display()
	if index == PlayerProgress.HOTBAR_MP_INDEX:
		if compact:
			return "2 MP %s" % PlayerProgress.get_magic_flask_display()
		return "2: Magic Flask %s" % PlayerProgress.get_magic_flask_display()

	var backpack_index := PlayerProgress.get_hotbar_assignment(index)
	if backpack_index >= 0:
		var slot := PlayerProgress.get_backpack_slot(backpack_index)
		var item_id := String(slot.get("item_id", ""))
		var count := int(slot.get("count", 0))
		if not item_id.is_empty() and count > 0:
			if compact:
				return "%d  %s x%d" % [index + 1, _get_item_short_name(item_id), count]
			return "%d: %s x%d" % [index + 1, PlayerProgress.get_item_display_name(item_id), count]

	if compact:
		var requirement_name := PlayerProgress.get_hotbar_requirement_name(index)
		if not requirement_name.is_empty():
			return "%d  %s --" % [index + 1, _get_hotbar_requirement_short_name(index)]
		return "%d  Empty" % (index + 1)
	var requirement_name := PlayerProgress.get_hotbar_requirement_name(index)
	if not requirement_name.is_empty():
		return "%d: %s Empty" % [index + 1, requirement_name]
	return "%d: Empty" % (index + 1)


func _get_hotbar_restriction_message(index: int) -> String:
	if index == PlayerProgress.HOTBAR_HP_INDEX or index == PlayerProgress.HOTBAR_MP_INDEX:
		return "Slots 1 and 2 are fixed flasks"
	var requirement_name := PlayerProgress.get_hotbar_requirement_name(index)
	if requirement_name.is_empty():
		return "Choose a backpack item first"
	return "Slot %d only accepts %s" % [index + 1, requirement_name]


func _get_hotbar_requirement_short_name(index: int) -> String:
	match index:
		PlayerProgress.HOTBAR_HP_INDEX:
			return "Life"
		PlayerProgress.HOTBAR_MP_INDEX:
			return "MP"
		_:
			return "Empty"


func _get_item_short_name(item_id: String) -> String:
	match item_id:
		PlayerProgress.ITEM_HP_DRAUGHT, PlayerProgress.LEGACY_ITEM_HP_DRAUGHT:
			return "Life+1"
		PlayerProgress.ITEM_MP_DRAUGHT, PlayerProgress.LEGACY_ITEM_MP_DRAUGHT:
			return "MP+1"
		_:
			return PlayerProgress.get_item_display_name(item_id)


func _use_hotbar_item(index: int) -> void:
	if inventory_overlay.visible or pause_overlay.visible or (_attribute_overlay != null and _attribute_overlay.visible) or failure_panel.visible or completion_panel.visible:
		return
	var result := PlayerProgress.use_hotbar_item(index, _bound_stats, _bound_player)
	show_message(String(result.get("message", "")), 1.6)
	if bool(result.get("used", false)):
		SoundManager.play_heal()
	_refresh_inventory_ui()


func _kill_current_room_enemies() -> int:
	var current_scene: Node = get_tree().current_scene
	if current_scene == null:
		return 0
	var defeated_count: int = 0
	var stack: Array[Node] = [current_scene]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		var stats: CombatStats = _get_test_kill_stats(node)
		if stats == null or stats.hp <= 0:
			continue
		stats.set_hp(0)
		defeated_count += 1
	return defeated_count


func _get_test_kill_stats(node: Node) -> CombatStats:
	if node == null or node == _bound_player:
		return null
	if node is Player:
		return null
	if not node.has_signal("died"):
		return null
	return node.get("stats") as CombatStats


func _ensure_input_actions() -> void:
	_add_key_action("inventory", KEY_I)
	_add_key_action("attributes", KEY_P)
	_add_key_action("use_item_1", KEY_1)
	_add_key_action("use_item_2", KEY_2)
	_add_key_action("use_item_3", KEY_3)
	_add_key_action("use_item_4", KEY_4)
	_add_key_action("interact", KEY_E)
	_add_key_action("map", KEY_M)
	_add_key_action("pause", KEY_ESCAPE)


func _add_key_action(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	for event in InputMap.action_get_events(action_name):
		if event is InputEventKey and (event.keycode == keycode or event.physical_keycode == keycode):
			return

	var key_event := InputEventKey.new()
	key_event.keycode = keycode
	key_event.physical_keycode = keycode
	InputMap.action_add_event(action_name, key_event)


func _build_level_up_overlay() -> void:
	if _level_up_overlay != null: return
	_level_up_overlay = Control.new()
	_level_up_overlay.name = "LevelUpOverlay"
	_level_up_overlay.visible = false
	_level_up_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_level_up_overlay.anchor_right = 1.0
	_level_up_overlay.anchor_bottom = 1.0
	$Root.add_child(_level_up_overlay)

	var dimmer := ColorRect.new()
	dimmer.anchor_right = 1.0
	dimmer.anchor_bottom = 1.0
	dimmer.color = Color(0.02, 0.03, 0.035, 0.85)
	_level_up_overlay.add_child(dimmer)

	var panel := Panel.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -300.0
	panel.offset_top = -250.0
	panel.offset_right = 300.0
	panel.offset_bottom = 250.0
	panel.add_theme_stylebox_override("panel", _create_map_stylebox(Color(0.045, 0.075, 0.085, 0.94), Color(0.72, 0.86, 0.92, 0.2), 5))
	_level_up_overlay.add_child(panel)

	_create_save_menu_label(panel, "Level Up", Rect2(20.0, 16.0, 560.0, 28.0), 24, Color(0.94, 0.98, 1.0, 1.0)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lu_souls_label = _create_save_menu_label(panel, "Souls: 0", Rect2(20.0, 56.0, 280.0, 24.0), 16, Color(0.9, 0.8, 0.4, 1.0))
	_lu_cost_label = _create_save_menu_label(panel, "Cost: 0", Rect2(300.0, 56.0, 280.0, 24.0), 16, Color(0.9, 0.8, 0.4, 1.0))
	_lu_hint_label = _create_save_menu_label(panel, "", Rect2(20.0, 80.0, 560.0, 20.0), 14, Color(0.9, 0.3, 0.3, 1.0))
	_lu_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var stat_names = ["vig", "mnd", "end", "str_stat", "dex", "int_stat", "vit"]
	var display_names = ["Vigor", "Mind", "Endurance", "Strength", "Dexterity", "Intelligence", "Vitality"]
	for i in range(7):
		var y_pos = 100.0 + i * 36.0
		_create_save_menu_label(panel, display_names[i], Rect2(40.0, y_pos, 120.0, 24.0), 16, Color(1, 1, 1, 1))
		var val_label = _create_save_menu_label(panel, "10", Rect2(160.0, y_pos, 40.0, 24.0), 16, Color(1, 1, 1, 1))
		_lu_stat_labels[stat_names[i]] = val_label

		var minus_btn = _create_inventory_button(panel, Rect2(210.0, y_pos, 28.0, 28.0), 16)
		minus_btn.text = "-"
		minus_btn.pressed.connect(_on_lu_stat_changed.bind(stat_names[i], -1))

		var plus_btn = _create_inventory_button(panel, Rect2(242.0, y_pos, 28.0, 28.0), 16)
		plus_btn.text = "+"
		plus_btn.pressed.connect(_on_lu_stat_changed.bind(stat_names[i], 1))

	var d_names = ["HP", "MP", "SP", "Attack", "Defense"]
	for i in range(5):
		var y_pos = 100.0 + i * 36.0
		_create_save_menu_label(panel, d_names[i], Rect2(350.0, y_pos, 100.0, 24.0), 16, Color(0.7, 0.8, 0.9, 1.0))
		var d_val_label = _create_save_menu_label(panel, "0", Rect2(450.0, y_pos, 80.0, 24.0), 16, Color(0.8, 0.9, 1.0, 1.0))
		_lu_derived_labels[d_names[i]] = d_val_label

	var confirm_btn = _create_inventory_button(panel, Rect2(100.0, 420.0, 160.0, 36.0), 16)
	confirm_btn.text = "Confirm"
	confirm_btn.pressed.connect(_on_lu_confirm_pressed)

	var close_btn = _create_inventory_button(panel, Rect2(340.0, 420.0, 160.0, 36.0), 16)
	close_btn.text = "Close"
	close_btn.pressed.connect(_close_level_up_menu)

func _on_save_point_level_up_button_pressed() -> void:
	_hide_save_point_menu_without_resume()
	_lu_pending_stats = {
		"vig": PlayerProgress.vig,
		"mnd": PlayerProgress.mnd,
		"end": PlayerProgress.end,
		"str_stat": PlayerProgress.str_stat,
		"dex": PlayerProgress.dex,
		"int_stat": PlayerProgress.int_stat,
		"vit": PlayerProgress.vit
	}
	_lu_pending_level = PlayerProgress.level
	_lu_total_cost = 0
	_lu_hint_label.text = ""
	_refresh_level_up_menu()
	_level_up_overlay.visible = true

func _on_lu_stat_changed(stat: String, delta: int) -> void:
	_lu_hint_label.text = ""
	var current = _lu_pending_stats[stat]
	var base = PlayerProgress.get(stat)
	if current + delta < base: return

	if delta > 0:
		var cost = PlayerProgress.get_upgrade_cost(_lu_pending_level)
		if _lu_total_cost + cost > PlayerProgress.souls:
			_lu_hint_label.text = "Not enough Souls!"
			return
		_lu_total_cost += cost
		_lu_pending_level += 1
		_lu_pending_stats[stat] += 1
	else:
		_lu_pending_level -= 1
		var cost = PlayerProgress.get_upgrade_cost(_lu_pending_level)
		_lu_total_cost -= cost
		_lu_pending_stats[stat] -= 1
	_refresh_level_up_menu()

func _refresh_level_up_menu() -> void:
	_lu_souls_label.text = "Souls: %d" % PlayerProgress.souls
	_lu_cost_label.text = "Cost: %d / Next: %d" % [_lu_total_cost, PlayerProgress.get_upgrade_cost(_lu_pending_level)]
	for stat in _lu_stat_labels:
		_lu_stat_labels[stat].text = str(_lu_pending_stats[stat])

	_lu_derived_labels["HP"].text = "%d -> %d" % [PlayerProgress.get_derived_max_hp(), PlayerProgress.get_derived_max_hp(_lu_pending_stats["vig"])]
	_lu_derived_labels["MP"].text = "%d -> %d" % [PlayerProgress.get_derived_max_mp(), PlayerProgress.get_derived_max_mp(_lu_pending_stats["mnd"])]
	_lu_derived_labels["SP"].text = "%d -> %d" % [PlayerProgress.get_derived_max_sp(), PlayerProgress.get_derived_max_sp(_lu_pending_stats["end"])]
	var cur_def = PlayerProgress.get_derived_defense()
	var new_def = PlayerProgress.get_derived_defense(_lu_pending_stats["end"], _lu_pending_stats["vit"])
	_lu_derived_labels["Defense"].text = "%d -> %d" % [cur_def, new_def]
	var cur_ss = PlayerProgress.get_short_sword_attack(15)
	var new_ss = PlayerProgress.get_short_sword_attack(15, _lu_pending_stats["dex"])
	var cur_gs = PlayerProgress.get_greatsword_attack(15)
	var new_gs = PlayerProgress.get_greatsword_attack(15, _lu_pending_stats["str_stat"])
	_lu_derived_labels["Attack"].text = "SS %d->%d / GS %d->%d" % [cur_ss, new_ss, cur_gs, new_gs]

func _on_lu_confirm_pressed() -> void:
	if _lu_total_cost > 0 and _lu_total_cost <= PlayerProgress.souls:
		PlayerProgress.souls -= _lu_total_cost
		PlayerProgress.level = _lu_pending_level
		PlayerProgress.vig = _lu_pending_stats["vig"]
		PlayerProgress.mnd = _lu_pending_stats["mnd"]
		PlayerProgress.end = _lu_pending_stats["end"]
		PlayerProgress.str_stat = _lu_pending_stats["str_stat"]
		PlayerProgress.dex = _lu_pending_stats["dex"]
		PlayerProgress.int_stat = _lu_pending_stats["int_stat"]
		PlayerProgress.vit = _lu_pending_stats["vit"]
		if _bound_stats != null:
			PlayerProgress.apply_level_up_to(_bound_stats)
		PlayerProgress.changed.emit()
		SoundManager.play_reward()
	_close_level_up_menu()

func _close_level_up_menu() -> void:
	_level_up_overlay.visible = false
	show_save_point_menu("Save Point", _save_point_destinations)
