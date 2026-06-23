extends Node2D

const REWARD_PICKUP_SCENE := preload("res://scenes/items/RewardPickup.tscn")
const BOSS_REWARD_ID := "level_03_boss_reward"
const PREVIOUS_LEVEL_SCENE := "res://scenes/levels/SaveRoom.tscn"
const SECRET_ROOM_SCENE := "res://scenes/levels/SecretRoom.tscn"
const SECOND_AREA_SCENE := "res://scenes/levels/SecondArea01.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const PREVIOUS_LEVEL_DELAY: float = 1.25
const LEVEL_ID := "level_03"
const PREVIOUS_LEVEL_ID := "save_room"
const SECRET_ROOM_ID := "secret_room"
const SECOND_AREA_ID := "second_area_01"

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var previous_level_area: Area2D = $PreviousLevelArea
@onready var boss_loop_teleporter_area: Area2D = $BossLoopTeleporterArea
@onready var boss_loop_teleporter_visual: Node2D = $BossLoopTeleporterArea/Visual
@onready var boss_right_teleporter_area: Area2D = $BossRightTeleporterArea
@onready var boss_right_teleporter_visual: Node2D = $BossRightTeleporterArea/Visual
@onready var death_zone: Area2D = $DeathZone
@onready var boss: Node = $BossToad

var _completed: bool = false
var _boss_defeated: bool = false
var _reward_spawned: bool = false
var _pending_reward_position: Vector2 = Vector2.ZERO
var _near_previous: bool = false
var _near_boss_loop_teleporter: bool = false
var _near_boss_right_teleporter: bool = false


func _ready() -> void:
	player.global_position = _get_player_spawn_position()
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	previous_level_area.body_entered.connect(_on_previous_level_body_entered)
	previous_level_area.body_exited.connect(_on_previous_level_body_exited)
	boss_loop_teleporter_area.body_entered.connect(_on_boss_loop_teleporter_body_entered)
	boss_loop_teleporter_area.body_exited.connect(_on_boss_loop_teleporter_body_exited)
	boss_right_teleporter_area.body_entered.connect(_on_boss_right_teleporter_body_entered)
	boss_right_teleporter_area.body_exited.connect(_on_boss_right_teleporter_body_exited)
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	_setup_boss()
	PlayerProgress.changed.connect(_on_player_progress_changed)
	_update_boss_loop_teleporter_state()
	_update_boss_right_teleporter_state()
	hud.show_message("Boss room", 1.6)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _near_boss_loop_teleporter:
		_try_use_boss_loop_teleporter()
		get_viewport().set_input_as_handled()
	elif _near_boss_right_teleporter:
		_try_use_boss_right_teleporter()
		get_viewport().set_input_as_handled()
	elif _near_previous:
		_try_use_previous_level()
		get_viewport().set_input_as_handled()


func _on_previous_level_body_entered(body: Node2D) -> void:
	if _completed or body != player:
		return
	_near_previous = true
	hud.show_message("Face the entrance and press E", 1.8)


func _on_previous_level_body_exited(body: Node2D) -> void:
	if body == player:
		_near_previous = false


func _try_use_previous_level() -> void:
	if _completed:
		return
	if not _is_player_facing_area(previous_level_area):
		hud.show_message("Face the entrance and press E", 1.4)
		return
	_completed = true
	PlayerProgress.set_next_level_spawn(PREVIOUS_LEVEL_ID, PlayerProgress.SPAWN_EXIT)
	hud.show_message("Returning to save room", PREVIOUS_LEVEL_DELAY)
	call_deferred("_go_to_previous_level")


func _on_boss_loop_teleporter_body_entered(body: Node2D) -> void:
	if _completed or body != player:
		return
	_near_boss_loop_teleporter = true
	if _is_boss_loop_teleporter_active():
		hud.show_message("Face the teleporter and press E", 1.8)
	else:
		hud.show_message("The teleporter is dormant", 1.8)


func _on_boss_loop_teleporter_body_exited(body: Node2D) -> void:
	if body == player:
		_near_boss_loop_teleporter = false


func _try_use_boss_loop_teleporter() -> void:
	if _completed:
		return
	if not _is_boss_loop_teleporter_active():
		hud.show_message("The teleporter is dormant", 1.6)
		return
	if not _is_player_facing_area(boss_loop_teleporter_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_completed = true
	PlayerProgress.set_next_level_spawn(SECRET_ROOM_ID, PlayerProgress.SPAWN_BOSS_LOOP)
	hud.show_message("Hidden room ahead", PREVIOUS_LEVEL_DELAY)
	call_deferred("_go_to_secret_room")


func _on_boss_right_teleporter_body_entered(body: Node2D) -> void:
	if _completed or body != player:
		return
	_near_boss_right_teleporter = true
	if _is_boss_right_teleporter_active():
		hud.show_message("Face the teleporter and press E", 1.8)
	else:
		hud.show_message("The teleporter is dormant", 1.8)


func _on_boss_right_teleporter_body_exited(body: Node2D) -> void:
	if body == player:
		_near_boss_right_teleporter = false


func _try_use_boss_right_teleporter() -> void:
	if _completed:
		return
	if not _is_boss_right_teleporter_active():
		hud.show_message("The teleporter is dormant", 1.6)
		return
	if not _is_player_facing_area(boss_right_teleporter_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_completed = true
	PlayerProgress.set_next_level_spawn(SECOND_AREA_ID, PlayerProgress.SPAWN_START)
	hud.show_message("Next area ahead", PREVIOUS_LEVEL_DELAY)
	call_deferred("_go_to_second_area")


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


func _on_boss_died(_boss) -> void:
	if _boss_defeated:
		return
	_boss_defeated = true
	PlayerProgress.mark_level_cleared(LEVEL_ID)
	SoundManager.play_level_clear()
	var soul_result := PlayerProgress.grant_souls_once("level_03_boss", PlayerProgress.get_enemy_soul_reward(_boss))
	hud.show_progress_gain(soul_result)
	hud.show_message("Boss defeated", 2.0)
	if _boss is Node2D:
		_pending_reward_position = (_boss as Node2D).global_position + Vector2(0.0, -62.0)
	else:
		_pending_reward_position = player.global_position + Vector2(48.0, -24.0)
	call_deferred("_spawn_boss_reward")


func _setup_boss() -> void:
	_boss_defeated = PlayerProgress.is_level_cleared(LEVEL_ID)
	if _boss_defeated:
		if boss is Node2D:
			_pending_reward_position = (boss as Node2D).global_position + Vector2(0.0, -62.0)
		else:
			_pending_reward_position = player.global_position + Vector2(48.0, -24.0)
		if is_instance_valid(boss):
			boss.queue_free()
		if not PlayerProgress.is_reward_claimed(BOSS_REWARD_ID):
			call_deferred("_spawn_boss_reward")
		return
	if boss.has_signal("died"):
		boss.died.connect(_on_boss_died)


func _spawn_boss_reward() -> void:
	if _reward_spawned:
		return
	_reward_spawned = true
	var reward_pickup = REWARD_PICKUP_SCENE.instantiate()
	add_child(reward_pickup)
	if reward_pickup is Node2D:
		(reward_pickup as Node2D).global_position = _pending_reward_position
	reward_pickup.set("reward_id", BOSS_REWARD_ID)
	reward_pickup.set("reward_name", "Toad King's Sigil")
	reward_pickup.set("unlock_skill_id", PlayerProgress.SKILL_TOAD_BURST)
	reward_pickup.connect("picked_up", Callable(self, "_on_boss_reward_picked_up"))
	hud.show_message("Boss reward appeared", 2.0)


func _on_boss_reward_picked_up(newly_claimed: bool, summary: String) -> void:
	PlayerProgress.set_world_flag(PlayerProgress.LEVEL_02_SECRET_TELEPORTER_FLAG)
	hud.refresh_stats_panel()
	var details := summary
	if not details.is_empty():
		details += ", "
	details += "Second area teleporter opened"
	if newly_claimed:
		hud.show_reward_change("Boss Reward Acquired", details, 3.2)
	else:
		hud.show_message("Second area teleporter opened", 2.0)


func _go_to_previous_level() -> void:
	await get_tree().create_timer(PREVIOUS_LEVEL_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(PREVIOUS_LEVEL_SCENE)


func _go_to_secret_room() -> void:
	await get_tree().create_timer(PREVIOUS_LEVEL_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(SECRET_ROOM_SCENE)


func _go_to_second_area() -> void:
	await get_tree().create_timer(PREVIOUS_LEVEL_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(SECOND_AREA_SCENE)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _get_player_spawn_position() -> Vector2:
	var spawn_id := PlayerProgress.consume_next_level_spawn(LEVEL_ID)
	if spawn_id == PlayerProgress.SPAWN_BOSS_LOOP:
		PlayerProgress.set_world_flag(PlayerProgress.LEVEL_03_BOSS_LOOP_TELEPORTER_ACTIVE_FLAG)
		return boss_loop_teleporter_area.global_position + Vector2(86.0, 34.0)
	if spawn_id == PlayerProgress.SPAWN_BOSS_RIGHT:
		return boss_right_teleporter_area.global_position + Vector2(-86.0, 34.0)
	return player_spawn.global_position


func _on_player_progress_changed() -> void:
	_update_boss_loop_teleporter_state()
	_update_boss_right_teleporter_state()


func _is_boss_loop_teleporter_active() -> bool:
	return PlayerProgress.is_world_flag_set(PlayerProgress.LEVEL_03_BOSS_LOOP_TELEPORTER_ACTIVE_FLAG)


func _update_boss_loop_teleporter_state() -> void:
	if boss_loop_teleporter_visual.has_method("set_active"):
		boss_loop_teleporter_visual.call("set_active", _is_boss_loop_teleporter_active())


func _is_boss_right_teleporter_active() -> bool:
	return PlayerProgress.is_world_flag_set(PlayerProgress.SECRET_ROOM_BOSS_TELEPORTER_ACTIVE_FLAG)


func _update_boss_right_teleporter_state() -> void:
	if boss_right_teleporter_visual.has_method("set_active"):
		boss_right_teleporter_visual.call("set_active", _is_boss_right_teleporter_active())


func _is_player_facing_area(area: Area2D) -> bool:
	var direction_to_area := area.global_position.x - player.global_position.x
	return absf(direction_to_area) <= 18.0 or direction_to_area * float(player.facing_dir) > 0.0
