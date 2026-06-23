extends Node2D

const LEVEL_ID := "save_room"
const NEXT_LEVEL_ID := "level_03"
const PREVIOUS_LEVEL_ID := "level_02"
const SAVE_ROOM_SCENE := "res://scenes/levels/SaveRoom.tscn"
const NEXT_LEVEL_SCENE := "res://scenes/levels/Level03.tscn"
const PREVIOUS_LEVEL_SCENE := "res://scenes/levels/Level02.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const TRANSITION_DELAY: float = 0.85

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var boss_side_spawn: Marker2D = $BossSideSpawn
@onready var hud = $HUD
@onready var previous_level_area: Area2D = $PreviousLevelArea
@onready var next_level_area: Area2D = $NextLevelArea
@onready var save_area: Area2D = $SaveArea

var _transitioning: bool = false
var _near_previous: bool = false
var _near_next: bool = false
var _near_save: bool = false


func _ready() -> void:
	player.global_position = _get_player_spawn_position()
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	hud.save_point_restore_requested.connect(_on_save_point_restore_requested)
	hud.save_point_save_requested.connect(_on_save_point_save_requested)
	hud.save_point_teleport_requested.connect(_on_save_point_teleport_requested)
	previous_level_area.body_entered.connect(_on_previous_level_body_entered)
	previous_level_area.body_exited.connect(_on_previous_level_body_exited)
	next_level_area.body_entered.connect(_on_next_level_body_entered)
	next_level_area.body_exited.connect(_on_next_level_body_exited)
	save_area.body_entered.connect(_on_save_area_body_entered)
	save_area.body_exited.connect(_on_save_area_body_exited)
	PlayerProgress.discover_save_point(PlayerProgress.SAVE_POINT_SAVE_ROOM)
	hud.show_message("Save room", 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _near_save:
		_open_save_point_menu()
		get_viewport().set_input_as_handled()
	elif _near_next:
		_try_use_next_level()
		get_viewport().set_input_as_handled()
	elif _near_previous:
		_try_use_previous_level()
		get_viewport().set_input_as_handled()


func _on_previous_level_body_entered(body: Node2D) -> void:
	if _transitioning or body != player:
		return
	_near_previous = true
	hud.show_message("Face the entrance and press E", 1.8)


func _on_previous_level_body_exited(body: Node2D) -> void:
	if body == player:
		_near_previous = false


func _try_use_previous_level() -> void:
	if _transitioning:
		return
	if not _is_player_facing_area(previous_level_area):
		hud.show_message("Face the entrance and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(PREVIOUS_LEVEL_ID, PlayerProgress.SPAWN_EXIT)
	hud.show_message("Returning to second area", TRANSITION_DELAY)
	call_deferred("_go_to_previous_level")


func _on_next_level_body_entered(body: Node2D) -> void:
	if _transitioning or body != player:
		return
	_near_next = true
	hud.show_message("Face the exit and press E", 1.8)


func _on_next_level_body_exited(body: Node2D) -> void:
	if body == player:
		_near_next = false


func _try_use_next_level() -> void:
	if _transitioning:
		return
	if not _is_player_facing_area(next_level_area):
		hud.show_message("Face the exit and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(NEXT_LEVEL_ID, PlayerProgress.SPAWN_START)
	hud.show_message("Boss room ahead", TRANSITION_DELAY)
	call_deferred("_go_to_next_level")


func _on_save_area_body_entered(body: Node2D) -> void:
	if body != player:
		return
	_near_save = true
	hud.show_message("Press E at the save point", 1.8)


func _on_save_area_body_exited(body: Node2D) -> void:
	if body == player:
		_near_save = false


func _open_save_point_menu() -> void:
	if _transitioning:
		return
	_activate_current_bonfire()
	hud.show_save_point_menu("Save Point", PlayerProgress.get_save_point_destinations(PlayerProgress.SAVE_POINT_SAVE_ROOM))


func _on_save_point_restore_requested() -> void:
	if not _near_save or _transitioning:
		return
	player.stats.reset()
	_activate_current_bonfire()
	SoundManager.play_heal()
	hud.refresh_stats_panel()
	hud.show_message("Recovered", 1.5)


func _on_save_point_save_requested() -> void:
	if not _near_save or _transitioning:
		return
	_activate_current_bonfire()
	SoundManager.play_reward()
	hud.show_message("Saved", 1.5)


func _on_save_point_teleport_requested(save_point_id: String) -> void:
	if not _near_save or _transitioning:
		return
	var destination := PlayerProgress.get_save_point_data(save_point_id)
	if destination.is_empty():
		hud.show_message("Unknown save point", 1.5)
		return
	_transitioning = true
	PlayerProgress.capture_stats(player.stats)
	PlayerProgress.set_next_level_spawn(String(destination.get("level_id", "")), String(destination.get("spawn_id", PlayerProgress.SPAWN_SAVE)))
	hud.show_message("Warping to %s" % String(destination.get("display_name", "Save Point")), TRANSITION_DELAY)
	call_deferred("_go_to_save_point", String(destination.get("scene_path", "")))


func _restart_level() -> void:
	get_tree().paused = false
	SoundManager.play_restart()
	PlayerProgress.prepare_checkpoint_respawn()
	get_tree().call_deferred("change_scene_to_file", PlayerProgress.get_checkpoint_scene_path())


func _pause_level() -> void:
	get_tree().paused = true


func _resume_level() -> void:
	get_tree().paused = false


func _go_to_next_level() -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(NEXT_LEVEL_SCENE)


func _go_to_previous_level() -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(PREVIOUS_LEVEL_SCENE)


func _go_to_save_point(scene_path: String) -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	if not scene_path.is_empty():
		get_tree().change_scene_to_file(scene_path)


func _activate_current_bonfire() -> void:
	PlayerProgress.discover_save_point(PlayerProgress.SAVE_POINT_SAVE_ROOM)
	PlayerProgress.activate_bonfire(player.stats, SAVE_ROOM_SCENE, LEVEL_ID, PlayerProgress.SPAWN_SAVE, false)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _get_player_spawn_position() -> Vector2:
	var spawn_id := PlayerProgress.consume_next_level_spawn(LEVEL_ID)
	if spawn_id == PlayerProgress.SPAWN_EXIT:
		return boss_side_spawn.global_position
	if spawn_id == PlayerProgress.SPAWN_SAVE:
		return save_area.global_position + Vector2(72.0, 34.0)
	return player_spawn.global_position


func _is_player_facing_area(area: Area2D) -> bool:
	var direction_to_area := area.global_position.x - player.global_position.x
	return absf(direction_to_area) <= 18.0 or direction_to_area * float(player.facing_dir) > 0.0
