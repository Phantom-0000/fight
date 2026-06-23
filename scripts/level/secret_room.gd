extends Node2D

const LEVEL_ID := "secret_room"
const PREVIOUS_LEVEL_ID := "elite_room"
const BOSS_LEVEL_ID := "level_03"
const PREVIOUS_LEVEL_SCENE := "res://scenes/levels/EliteRoom.tscn"
const BOSS_LEVEL_SCENE := "res://scenes/levels/Level03.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const TRANSITION_DELAY: float = 0.85
const NPC_DIALOGUE := "Use the teleporter on my right.\nCross the boss room to reach the next area."

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var return_area: Area2D = $ReturnArea
@onready var npc_area: Area2D = $NpcArea
@onready var boss_teleporter_area: Area2D = $BossTeleporterArea
@onready var boss_teleporter_visual: Node2D = $BossTeleporterArea/Visual
@onready var death_zone: Area2D = $DeathZone

var _transitioning: bool = false
var _near_return: bool = false
var _near_npc: bool = false
var _near_boss_teleporter: bool = false


func _ready() -> void:
	player.global_position = _get_player_spawn_position()
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	return_area.body_entered.connect(_on_return_area_body_entered)
	return_area.body_exited.connect(_on_return_area_body_exited)
	npc_area.body_entered.connect(_on_npc_area_body_entered)
	npc_area.body_exited.connect(_on_npc_area_body_exited)
	boss_teleporter_area.body_entered.connect(_on_boss_teleporter_body_entered)
	boss_teleporter_area.body_exited.connect(_on_boss_teleporter_body_exited)
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	PlayerProgress.changed.connect(_on_player_progress_changed)
	_update_boss_teleporter_state()
	hud.show_message("Hidden room", 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _near_npc:
		_try_talk_to_npc()
		get_viewport().set_input_as_handled()
	elif _near_boss_teleporter:
		_try_use_boss_teleporter()
		get_viewport().set_input_as_handled()
	elif _near_return:
		_try_return_to_second_area()
		get_viewport().set_input_as_handled()


func _on_return_area_body_entered(body: Node2D) -> void:
	if _transitioning or body != player:
		return
	_near_return = true
	hud.show_message("Face the teleporter and press E", 1.8)


func _on_return_area_body_exited(body: Node2D) -> void:
	if body == player:
		_near_return = false


func _try_return_to_second_area() -> void:
	if _transitioning:
		return
	if not _is_player_facing_area(return_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(PREVIOUS_LEVEL_ID, PlayerProgress.SPAWN_SECRET)
	hud.show_message("Returning to elite room", TRANSITION_DELAY)
	call_deferred("_go_to_previous_level")


func _on_npc_area_body_entered(body: Node2D) -> void:
	if _transitioning or body != player:
		return
	_near_npc = true
	hud.show_message("Press E to talk", 1.8)


func _on_npc_area_body_exited(body: Node2D) -> void:
	if body == player:
		_near_npc = false


func _try_talk_to_npc() -> void:
	if _transitioning:
		return
	if not _is_player_facing_area(npc_area):
		hud.show_message("Face the NPC and press E", 1.4)
		return
	PlayerProgress.set_world_flag(PlayerProgress.SECRET_ROOM_BOSS_TELEPORTER_ACTIVE_FLAG)
	_update_boss_teleporter_state()
	hud.show_message(NPC_DIALOGUE, 3.0)


func _on_boss_teleporter_body_entered(body: Node2D) -> void:
	if _transitioning or body != player:
		return
	_near_boss_teleporter = true
	if _is_boss_teleporter_active():
		hud.show_message("Face the teleporter and press E", 1.8)
	else:
		hud.show_message("Talk to the NPC first", 1.8)


func _on_boss_teleporter_body_exited(body: Node2D) -> void:
	if body == player:
		_near_boss_teleporter = false


func _try_use_boss_teleporter() -> void:
	if _transitioning:
		return
	if not _is_boss_teleporter_active():
		hud.show_message("Talk to the NPC first", 1.6)
		return
	if not _is_player_facing_area(boss_teleporter_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(BOSS_LEVEL_ID, PlayerProgress.SPAWN_BOSS_LOOP)
	hud.show_message("Boss room link opened", TRANSITION_DELAY)
	call_deferred("_go_to_boss_level")


func _on_death_zone_body_entered(body: Node2D) -> void:
	if body == player:
		hud.show_failure("You Fell")


func _restart_level() -> void:
	get_tree().paused = false
	SoundManager.play_restart()
	PlayerProgress.prepare_checkpoint_respawn()
	get_tree().call_deferred("change_scene_to_file", PlayerProgress.get_checkpoint_scene_path())


func _pause_level() -> void:
	get_tree().paused = true


func _resume_level() -> void:
	get_tree().paused = false


func _go_to_previous_level() -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(PREVIOUS_LEVEL_SCENE)


func _go_to_boss_level() -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(BOSS_LEVEL_SCENE)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _get_player_spawn_position() -> Vector2:
	var spawn_id := PlayerProgress.consume_next_level_spawn(LEVEL_ID)
	if spawn_id == PlayerProgress.SPAWN_BOSS_LOOP:
		return boss_teleporter_area.global_position + Vector2(-92.0, 34.0)
	return player_spawn.global_position


func _on_player_progress_changed() -> void:
	_update_boss_teleporter_state()


func _is_boss_teleporter_active() -> bool:
	return (
		PlayerProgress.is_world_flag_set(PlayerProgress.SECRET_ROOM_BOSS_TELEPORTER_ACTIVE_FLAG)
		or PlayerProgress.is_world_flag_set(PlayerProgress.LEVEL_03_BOSS_LOOP_TELEPORTER_ACTIVE_FLAG)
	)


func _update_boss_teleporter_state() -> void:
	if boss_teleporter_visual.has_method("set_active"):
		boss_teleporter_visual.call("set_active", _is_boss_teleporter_active())


func _is_player_facing_area(area: Area2D) -> bool:
	var direction_to_area := area.global_position.x - player.global_position.x
	return absf(direction_to_area) <= 18.0 or direction_to_area * float(player.facing_dir) > 0.0
