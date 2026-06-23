extends Node2D

const NEXT_LEVEL_SCENE := "res://scenes/levels/SaveRoom.tscn"
const PREVIOUS_LEVEL_SCENE := "res://scenes/levels/Level01.tscn"
const SECRET_ROOM_SCENE := "res://scenes/levels/EliteRoom.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const NEXT_LEVEL_DELAY: float = 1.25
const LEVEL_ID := "level_02"
const NEXT_LEVEL_ID := "save_room"
const PREVIOUS_LEVEL_ID := "level_01"
const SECRET_ROOM_ID := "elite_room"
const OPTIONAL_ENEMY_NAMES := ["ReedCaster"]

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var goal_area: Area2D = $GoalArea
@onready var previous_level_area: Area2D = $PreviousLevelArea
@onready var death_zone: Area2D = $DeathZone
@onready var enemies: Node2D = $Enemies
@onready var greatsword_pickup: Area2D = $GreatswordPickup
@onready var secret_teleporter_area: Area2D = $SecretTeleporterArea
@onready var secret_teleporter_visual: Node2D = $SecretTeleporterArea/Visual

var _completed: bool = false
var _remaining_required_enemies: int = 0
var _near_goal: bool = false
var _near_previous: bool = false
var _near_secret_teleporter: bool = false


func _ready() -> void:
	player.global_position = _get_player_spawn_position()
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	goal_area.body_entered.connect(_on_goal_body_entered)
	goal_area.body_exited.connect(_on_goal_body_exited)
	previous_level_area.body_entered.connect(_on_previous_level_body_entered)
	previous_level_area.body_exited.connect(_on_previous_level_body_exited)
	secret_teleporter_area.body_entered.connect(_on_secret_teleporter_body_entered)
	secret_teleporter_area.body_exited.connect(_on_secret_teleporter_body_exited)
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	if is_instance_valid(greatsword_pickup) and not greatsword_pickup.is_queued_for_deletion():
		greatsword_pickup.connect("picked_up", Callable(self, "_on_style_pickup_picked_up"))
	PlayerProgress.changed.connect(_on_player_progress_changed)
	_update_secret_teleporter_state()
	_setup_enemies()
	if PlayerProgress.is_level_cleared(LEVEL_ID):
		hud.show_message("Path to the save room is open", 1.8)
	else:
		hud.show_message("Area 2", 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _near_secret_teleporter:
		_try_use_secret_teleporter()
		get_viewport().set_input_as_handled()
	elif _near_goal:
		_try_use_goal()
		get_viewport().set_input_as_handled()
	elif _near_previous:
		_try_use_previous_level()
		get_viewport().set_input_as_handled()


func _on_goal_body_entered(body: Node2D) -> void:
	if _completed or body != player:
		return
	_near_goal = true
	hud.show_message("Face the exit and press E", 1.8)


func _on_goal_body_exited(body: Node2D) -> void:
	if body == player:
		_near_goal = false


func _try_use_goal() -> void:
	if _completed:
		return
	if not _is_player_facing_area(goal_area):
		hud.show_message("Face the exit and press E", 1.4)
		return
	_completed = true
	PlayerProgress.mark_level_cleared(LEVEL_ID)
	PlayerProgress.set_next_level_spawn(NEXT_LEVEL_ID, PlayerProgress.SPAWN_START)
	SoundManager.play_level_clear()
	hud.show_message("Save room ahead", NEXT_LEVEL_DELAY)
	call_deferred("_go_to_next_level")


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
	hud.show_message("Returning to first area", NEXT_LEVEL_DELAY)
	call_deferred("_go_to_previous_level")


func _on_secret_teleporter_body_entered(body: Node2D) -> void:
	if _completed or body != player:
		return
	_near_secret_teleporter = true
	if _is_secret_teleporter_active():
		hud.show_message("Face the teleporter and press E", 1.8)
	else:
		hud.show_message("The teleporter is dormant", 1.8)


func _on_secret_teleporter_body_exited(body: Node2D) -> void:
	if body == player:
		_near_secret_teleporter = false


func _try_use_secret_teleporter() -> void:
	if _completed:
		return
	if not _is_secret_teleporter_active():
		hud.show_message("The teleporter is dormant", 1.6)
		return
	if not _is_player_facing_area(secret_teleporter_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_completed = true
	PlayerProgress.set_next_level_spawn(SECRET_ROOM_ID, PlayerProgress.SPAWN_START)
	SoundManager.play_level_clear()
	hud.show_message("Elite room ahead", NEXT_LEVEL_DELAY)
	call_deferred("_go_to_secret_room")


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


func _go_to_next_level() -> void:
	await get_tree().create_timer(NEXT_LEVEL_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(NEXT_LEVEL_SCENE)


func _go_to_previous_level() -> void:
	await get_tree().create_timer(NEXT_LEVEL_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(PREVIOUS_LEVEL_SCENE)


func _go_to_secret_room() -> void:
	await get_tree().create_timer(NEXT_LEVEL_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(SECRET_ROOM_SCENE)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _get_player_spawn_position() -> Vector2:
	var spawn_id := PlayerProgress.consume_next_level_spawn(LEVEL_ID)
	if spawn_id == PlayerProgress.SPAWN_EXIT:
		return goal_area.global_position + Vector2(-120.0, 10.0)
	if spawn_id == PlayerProgress.SPAWN_SECRET:
		return secret_teleporter_area.global_position + Vector2(-86.0, 34.0)
	return player_spawn.global_position


func _setup_enemies() -> void:
	_remaining_required_enemies = 0
	for enemy in enemies.get_children():
		if PlayerProgress.is_enemy_defeated_since_bonfire(LEVEL_ID, enemy):
			enemy.queue_free()
			continue
		if enemy.has_signal("died"):
			if _is_required_enemy(enemy):
				_remaining_required_enemies += 1
			enemy.connect("died", Callable(self, "_on_enemy_died"))


func _on_enemy_died(_enemy) -> void:
	PlayerProgress.mark_enemy_defeated_since_bonfire(LEVEL_ID, _enemy)
	_grant_enemy_souls(_enemy)
	if not _is_required_enemy(_enemy):
		return
	_remaining_required_enemies = max(0, _remaining_required_enemies - 1)
	if _remaining_required_enemies <= 0:
		if _near_goal:
			hud.show_message("Face the exit and press E", 1.8)
		else:
			hud.show_message("Ground patrol cleared", 2.0)


func _is_required_enemy(enemy: Node) -> bool:
	if enemy == null:
		return false
	return not OPTIONAL_ENEMY_NAMES.has(String(enemy.name))


func _grant_enemy_souls(enemy: Node) -> void:
	var result := PlayerProgress.grant_enemy_souls(LEVEL_ID, enemy, player.stats)
	hud.show_progress_gain(result)


func _on_inventory_item_picked_up(_item_id: String, count: int, item_name: String) -> void:
	if PlayerProgress.is_flask_upgrade_item(_item_id):
		hud.show_reward_change("%s +%d" % [item_name, count], "Max uses increased. Bonfires refill it.", 2.8)
	else:
		hud.show_message("Picked up: %s x%d" % [item_name, count], 2.0)


func _on_inventory_item_pickup_failed(message: String) -> void:
	hud.show_message(message, 1.6)


func _on_style_pickup_picked_up(_style_id: String, style_name: String, newly_unlocked: bool) -> void:
	if newly_unlocked:
		hud.show_reward_change("%s Acquired" % style_name, "Style unlocked. Open Style with I.", 3.0)
	else:
		hud.show_message("%s already unlocked" % style_name, 1.6)


func _on_player_progress_changed() -> void:
	_update_secret_teleporter_state()


func _is_secret_teleporter_active() -> bool:
	return PlayerProgress.is_world_flag_set(PlayerProgress.LEVEL_02_SECRET_TELEPORTER_FLAG)


func _update_secret_teleporter_state() -> void:
	if secret_teleporter_visual.has_method("set_active"):
		secret_teleporter_visual.call("set_active", _is_secret_teleporter_active())


func _is_player_facing_area(area: Area2D) -> bool:
	var direction_to_area := area.global_position.x - player.global_position.x
	return absf(direction_to_area) <= 18.0 or direction_to_area * float(player.facing_dir) > 0.0
