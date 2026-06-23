extends Node2D

const REWARD_PICKUP_SCENE := preload("res://scenes/items/RewardPickup.tscn")
const ELITE_REWARD_ID := "elite_room_double_jump_reward"
const ELITE_REWARD_FALLBACK_POSITION := Vector2(780.0, 458.0)
const LEVEL_ID := "elite_room"
const PREVIOUS_LEVEL_ID := "level_02"
const NPC_ROOM_ID := "secret_room"
const PREVIOUS_LEVEL_SCENE := "res://scenes/levels/Level02.tscn"
const NPC_ROOM_SCENE := "res://scenes/levels/SecretRoom.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const TRANSITION_DELAY: float = 0.85

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var return_area: Area2D = $ReturnArea
@onready var npc_teleporter_area: Area2D = $NpcTeleporterArea
@onready var npc_teleporter_visual: Node2D = $NpcTeleporterArea/Visual
@onready var death_zone: Area2D = $DeathZone
@onready var elite: Node = $BirdElite

var _transitioning: bool = false
var _near_return: bool = false
var _near_npc_teleporter: bool = false
var _elite_defeated: bool = false
var _reward_spawned: bool = false
var _pending_reward_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	player.global_position = _get_player_spawn_position()
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	return_area.body_entered.connect(_on_return_area_body_entered)
	return_area.body_exited.connect(_on_return_area_body_exited)
	npc_teleporter_area.body_entered.connect(_on_npc_teleporter_body_entered)
	npc_teleporter_area.body_exited.connect(_on_npc_teleporter_body_exited)
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	_setup_elite()
	_update_npc_teleporter_state()
	hud.show_message("Elite room", 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _near_npc_teleporter:
		_try_use_npc_teleporter()
		get_viewport().set_input_as_handled()
	elif _near_return:
		_try_return_to_second_area()
		get_viewport().set_input_as_handled()


func _setup_elite() -> void:
	_elite_defeated = PlayerProgress.is_world_flag_set(PlayerProgress.ELITE_ROOM_BIRD_DEFEATED_FLAG)
	if _elite_defeated:
		if is_instance_valid(elite):
			elite.queue_free()
		if not PlayerProgress.is_reward_claimed(ELITE_REWARD_ID):
			_pending_reward_position = ELITE_REWARD_FALLBACK_POSITION
			call_deferred("_spawn_elite_reward")
		hud.show_message("Path to the hidden room is open", 1.8)
		return
	if elite.has_signal("died"):
		elite.connect("died", Callable(self, "_on_elite_died"))


func _on_elite_died(_enemy) -> void:
	_elite_defeated = true
	PlayerProgress.set_world_flag(PlayerProgress.ELITE_ROOM_BIRD_DEFEATED_FLAG)
	var soul_result := PlayerProgress.grant_enemy_souls_once(LEVEL_ID, _enemy, player.stats)
	hud.show_progress_gain(soul_result)
	_update_npc_teleporter_state()
	if _enemy is Node2D:
		_pending_reward_position = (_enemy as Node2D).global_position + Vector2(0.0, -62.0)
	else:
		_pending_reward_position = ELITE_REWARD_FALLBACK_POSITION
	call_deferred("_spawn_elite_reward")
	if _near_npc_teleporter:
		hud.show_message("Face the teleporter and press E", 1.8)
	else:
		hud.show_message("Path to the hidden room opened", 2.0)


func _spawn_elite_reward() -> void:
	if _reward_spawned or PlayerProgress.is_reward_claimed(ELITE_REWARD_ID):
		return
	_reward_spawned = true
	var reward_pickup = REWARD_PICKUP_SCENE.instantiate()
	add_child(reward_pickup)
	if reward_pickup is Node2D:
		(reward_pickup as Node2D).global_position = _pending_reward_position
	reward_pickup.set("reward_id", ELITE_REWARD_ID)
	reward_pickup.set("reward_name", "Wind Feather")
	reward_pickup.set("unlock_ability_id", PlayerProgress.ABILITY_DOUBLE_JUMP)
	reward_pickup.connect("picked_up", Callable(self, "_on_elite_reward_picked_up"))
	hud.show_message("Elite reward appeared", 2.0)


func _on_elite_reward_picked_up(newly_claimed: bool, summary: String) -> void:
	if newly_claimed:
		hud.show_reward_change("Elite Reward Acquired", summary, 3.2)
	else:
		hud.show_message("Reward already acquired", 1.6)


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
	hud.show_message("Returning to second area", TRANSITION_DELAY)
	call_deferred("_go_to_previous_level")


func _on_npc_teleporter_body_entered(body: Node2D) -> void:
	if _transitioning or body != player:
		return
	_near_npc_teleporter = true
	if _elite_defeated:
		hud.show_message("Face the teleporter and press E", 1.8)
	else:
		hud.show_message("Defeat the elite first", 1.8)


func _on_npc_teleporter_body_exited(body: Node2D) -> void:
	if body == player:
		_near_npc_teleporter = false


func _try_use_npc_teleporter() -> void:
	if _transitioning:
		return
	if not _elite_defeated:
		hud.show_message("Defeat the elite first", 1.6)
		return
	if not _is_player_facing_area(npc_teleporter_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(NPC_ROOM_ID, PlayerProgress.SPAWN_START)
	SoundManager.play_level_clear()
	hud.show_message("Hidden room ahead", TRANSITION_DELAY)
	call_deferred("_go_to_npc_room")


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


func _go_to_npc_room() -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(NPC_ROOM_SCENE)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _get_player_spawn_position() -> Vector2:
	if PlayerProgress.consume_next_level_spawn(LEVEL_ID) == PlayerProgress.SPAWN_SECRET:
		return npc_teleporter_area.global_position + Vector2(-92.0, 34.0)
	return player_spawn.global_position


func _update_npc_teleporter_state() -> void:
	if npc_teleporter_visual.has_method("set_active"):
		npc_teleporter_visual.call("set_active", _elite_defeated)


func _is_player_facing_area(area: Area2D) -> bool:
	var direction_to_area := area.global_position.x - player.global_position.x
	return absf(direction_to_area) <= 18.0 or direction_to_area * float(player.facing_dir) > 0.0
