extends Node2D

const INVENTORY_ITEM_PICKUP_SCENE := preload("res://scenes/items/InventoryItemPickup.tscn")
const NEXT_LEVEL_SCENE := "res://scenes/levels/Level02.tscn"
const DEMO_HUB_SCENE := "res://scenes/levels/DemoHub.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const NEXT_LEVEL_DELAY: float = 1.25
const LEVEL_ID := "level_01"
const NEXT_LEVEL_ID := "level_02"
const DEMO_HUB_ID := "demo_hub"

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var goal_area: Area2D = $GoalArea
@onready var hidden_teleporter_area: Area2D = $HiddenTeleporterArea
@onready var hidden_teleporter_visual: Node2D = $HiddenTeleporterArea/Visual
@onready var death_zone: Area2D = $DeathZone
@onready var enemies: Node2D = $Enemies

var _completed: bool = false
var _remaining_enemies: int = 0
var _near_goal: bool = false
var _near_hidden_teleporter: bool = false


func _ready() -> void:
	player.global_position = _get_player_spawn_position()
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	goal_area.body_entered.connect(_on_goal_body_entered)
	goal_area.body_exited.connect(_on_goal_body_exited)
	hidden_teleporter_area.body_entered.connect(_on_hidden_teleporter_body_entered)
	hidden_teleporter_area.body_exited.connect(_on_hidden_teleporter_body_exited)
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	PlayerProgress.changed.connect(_update_hidden_teleporter_state)
	_update_hidden_teleporter_state()
	_setup_enemies()
	if PlayerProgress.is_level_cleared(LEVEL_ID):
		hud.show_message("Path to the second area is open", 1.8)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _near_hidden_teleporter:
		_try_use_hidden_teleporter()
		get_viewport().set_input_as_handled()
	elif _near_goal:
		_try_use_goal()
		get_viewport().set_input_as_handled()


func _on_goal_body_entered(body: Node2D) -> void:
	if _completed or body != player:
		return
	_near_goal = true
	hud.show_message("Face the exit and press E", 1.8)


func _on_goal_body_exited(body: Node2D) -> void:
	if body == player:
		_near_goal = false


func _on_hidden_teleporter_body_entered(body: Node2D) -> void:
	if _completed or body != player:
		return
	_near_hidden_teleporter = true
	if _has_city_pass():
		hud.show_message("Face the hidden teleporter and press E", 1.8)
	else:
		hud.show_message("A yellow seal blocks this teleporter", 1.8)


func _on_hidden_teleporter_body_exited(body: Node2D) -> void:
	if body == player:
		_near_hidden_teleporter = false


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
	hud.show_message("Second area ahead", NEXT_LEVEL_DELAY)
	call_deferred("_go_to_next_level")


func _try_use_hidden_teleporter() -> void:
	if _completed:
		return
	if not _has_city_pass():
		hud.show_message("City Pass required", 1.6)
		return
	if not _is_player_facing_area(hidden_teleporter_area):
		hud.show_message("Face the hidden teleporter and press E", 1.4)
		return
	_completed = true
	PlayerProgress.set_next_level_spawn(DEMO_HUB_ID, PlayerProgress.SPAWN_START)
	hud.show_message("Demo hub ahead", NEXT_LEVEL_DELAY)
	call_deferred("_go_to_demo_hub")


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


func _go_to_demo_hub() -> void:
	await get_tree().create_timer(NEXT_LEVEL_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(DEMO_HUB_SCENE)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _get_player_spawn_position() -> Vector2:
	var spawn_id := PlayerProgress.consume_next_level_spawn(LEVEL_ID)
	if spawn_id == PlayerProgress.SPAWN_EXIT:
		return goal_area.global_position + Vector2(-66.0, 44.0)
	if spawn_id == PlayerProgress.SPAWN_SECRET:
		return hidden_teleporter_area.global_position + Vector2(92.0, 44.0)
	return player_spawn.global_position


func _setup_enemies() -> void:
	_remaining_enemies = 0
	for enemy in enemies.get_children():
		if PlayerProgress.is_enemy_defeated_since_bonfire(LEVEL_ID, enemy):
			enemy.queue_free()
			continue
		if enemy.has_signal("died"):
			_remaining_enemies += 1
			enemy.connect("died", Callable(self, "_on_enemy_died"))


func _on_enemy_died(enemy) -> void:
	PlayerProgress.mark_enemy_defeated_since_bonfire(LEVEL_ID, enemy)
	if enemy is Node2D and String((enemy as Node).name) == "Enemy2":
		call_deferred("_spawn_enemy_item_drop", (enemy as Node2D).global_position + Vector2(0.0, -34.0))
	_grant_enemy_souls(enemy)
	_remaining_enemies = max(0, _remaining_enemies - 1)
	if _remaining_enemies <= 0 and _near_goal:
		hud.show_message("Face the exit and press E", 1.8)


func _spawn_enemy_item_drop(drop_position: Vector2) -> void:
	var item_pickup = INVENTORY_ITEM_PICKUP_SCENE.instantiate()
	item_pickup.set("pickup_id", "level_01_enemy2_magic_flask_upgrade")
	item_pickup.set("item_id", PlayerProgress.ITEM_MP_DRAUGHT)
	item_pickup.set("count", 1)
	add_child(item_pickup)
	if item_pickup is Node2D:
		(item_pickup as Node2D).global_position = drop_position
	item_pickup.connect("picked_up", Callable(self, "_on_inventory_item_picked_up"))
	item_pickup.connect("pickup_failed", Callable(self, "_on_inventory_item_pickup_failed"))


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


func _is_player_facing_area(area: Area2D) -> bool:
	var direction_to_area := area.global_position.x - player.global_position.x
	return absf(direction_to_area) <= 18.0 or direction_to_area * float(player.facing_dir) > 0.0


func _has_city_pass() -> bool:
	return PlayerProgress.is_world_flag_set(PlayerProgress.MOLE_PASS_FLAG)


func _update_hidden_teleporter_state() -> void:
	if hidden_teleporter_visual.has_method("set_active"):
		hidden_teleporter_visual.call("set_active", _has_city_pass())
