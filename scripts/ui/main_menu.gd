extends Control

const FIRST_LEVEL_SCENE := "res://scenes/levels/Level01.tscn"
const SECOND_LEVEL_SCENE := "res://scenes/levels/Level02.tscn"
const SAVE_ROOM_SCENE := "res://scenes/levels/SaveRoom.tscn"
const BOSS_LEVEL_SCENE := "res://scenes/levels/Level03.tscn"
const ELITE_ROOM_SCENE := "res://scenes/levels/EliteRoom.tscn"
const NPC_ROOM_SCENE := "res://scenes/levels/SecretRoom.tscn"
const SECOND_AREA_01_SCENE := "res://scenes/levels/SecondArea01.tscn"
const SECOND_AREA_02_SCENE := "res://scenes/levels/SecondArea02.tscn"
const SECOND_AREA_03_SCENE := "res://scenes/levels/SecondArea03.tscn"
const SECOND_AREA_04_SCENE := "res://scenes/levels/SecondArea04.tscn"
const SELECT_MODE_STAGES := "stages"
const SELECT_MODE_ROOMS := "rooms"
const STAGE_1_ID := "stage_1"
const STAGE_2_ID := "stage_2"

@onready var start_button: Button = $MenuPanel/StartButton
@onready var level_select_button: Button = $MenuPanel/LevelSelectButton
@onready var end_button: Button = $MenuPanel/EndButton
@onready var level_buttons_panel: Control = $MenuPanel/LevelButtonsPanel
@onready var level_01_button: Button = $MenuPanel/LevelButtonsPanel/Level01Button
@onready var level_02_button: Button = $MenuPanel/LevelButtonsPanel/Level02Button
@onready var save_room_button: Button = $MenuPanel/LevelButtonsPanel/SaveRoomButton
@onready var boss_button: Button = $MenuPanel/LevelButtonsPanel/BossButton
@onready var elite_room_button: Button = $MenuPanel/LevelButtonsPanel/EliteRoomButton
@onready var npc_room_button: Button = $MenuPanel/LevelButtonsPanel/NpcRoomButton
@onready var back_button: Button = $MenuPanel/LevelButtonsPanel/BackButton

var _level_select_buttons: Array[Button] = []
var _level_select_entries: Array[Dictionary] = []
var _level_select_mode := SELECT_MODE_STAGES


func _ready() -> void:
	get_tree().paused = false
	level_buttons_panel.visible = false
	_level_select_buttons = [
		level_01_button,
		level_02_button,
		save_room_button,
		boss_button,
		elite_room_button,
		npc_room_button,
	]
	start_button.pressed.connect(_on_start_button_pressed)
	level_select_button.pressed.connect(_on_level_select_button_pressed)
	end_button.pressed.connect(_on_end_button_pressed)
	for index in range(_level_select_buttons.size()):
		_level_select_buttons[index].pressed.connect(_on_level_select_slot_pressed.bind(index))
	back_button.pressed.connect(_on_back_button_pressed)
	start_button.grab_focus()


func _on_start_button_pressed() -> void:
	PlayerProgress.reset_session()
	get_tree().change_scene_to_file(FIRST_LEVEL_SCENE)


func _on_level_select_button_pressed() -> void:
	level_buttons_panel.visible = true
	start_button.visible = false
	level_select_button.visible = false
	end_button.visible = false
	_show_stage_select()


func _on_back_button_pressed() -> void:
	if _level_select_mode == SELECT_MODE_ROOMS:
		_show_stage_select()
		return
	level_buttons_panel.visible = false
	start_button.visible = true
	level_select_button.visible = true
	end_button.visible = true
	level_select_button.grab_focus()


func _on_level_select_slot_pressed(index: int) -> void:
	if index < 0 or index >= _level_select_entries.size():
		return
	var entry := _level_select_entries[index]
	var stage_id := String(entry.get("stage_id", ""))
	if not stage_id.is_empty():
		_show_room_select(stage_id)
		return
	_start_test_level(String(entry.get("scene_path", "")), String(entry.get("level_id", "")))


func _show_stage_select() -> void:
	_level_select_mode = SELECT_MODE_STAGES
	_configure_level_select([
		_stage_entry("Stage 1: Toad Route", STAGE_1_ID),
		_stage_entry("Stage 2: Lower Route", STAGE_2_ID),
	], "Back")


func _show_room_select(stage_id: String) -> void:
	_level_select_mode = SELECT_MODE_ROOMS
	match stage_id:
		STAGE_2_ID:
			_configure_level_select([
				_room_entry("Area 2-1", SECOND_AREA_01_SCENE, "second_area_01"),
				_room_entry("Area 2-2", SECOND_AREA_02_SCENE, "second_area_02"),
				_room_entry("Area 2-3", SECOND_AREA_03_SCENE, "second_area_03"),
				_room_entry("Area 2-4", SECOND_AREA_04_SCENE, "second_area_04"),
			], "Stages")
		_:
			_configure_level_select([
				_room_entry("Area 1", FIRST_LEVEL_SCENE, "level_01"),
				_room_entry("Area 2", SECOND_LEVEL_SCENE, "level_02"),
				_room_entry("Save Room", SAVE_ROOM_SCENE, "save_room"),
				_room_entry("Toad Boss", BOSS_LEVEL_SCENE, "level_03"),
				_room_entry("Elite Room", ELITE_ROOM_SCENE, "elite_room"),
				_room_entry("NPC Room", NPC_ROOM_SCENE, "secret_room"),
			], "Stages")


func _configure_level_select(entries: Array, back_label: String) -> void:
	_level_select_entries.clear()
	for entry in entries:
		_level_select_entries.append(entry)
	for index in range(_level_select_buttons.size()):
		var button := _level_select_buttons[index]
		var has_entry := index < _level_select_entries.size()
		button.visible = has_entry
		button.disabled = not has_entry
		if has_entry:
			button.text = String(_level_select_entries[index].get("label", ""))
	var back_top := 40.0 * float(_level_select_entries.size()) + 10.0
	back_button.offset_top = back_top
	back_button.offset_bottom = back_top + 32.0
	back_button.text = back_label
	if not _level_select_buttons.is_empty():
		_level_select_buttons[0].grab_focus()


func _stage_entry(label: String, stage_id: String) -> Dictionary:
	return {
		"label": label,
		"stage_id": stage_id,
	}


func _room_entry(label: String, scene_path: String, level_id: String) -> Dictionary:
	return {
		"label": label,
		"scene_path": scene_path,
		"level_id": level_id,
	}


func _start_test_level(scene_path: String, level_id: String) -> void:
	if scene_path.is_empty() or level_id.is_empty():
		return
	PlayerProgress.reset_session()
	PlayerProgress.set_default_checkpoint(scene_path, level_id, PlayerProgress.SPAWN_START)
	get_tree().change_scene_to_file(scene_path)


func _on_end_button_pressed() -> void:
	get_tree().quit()
