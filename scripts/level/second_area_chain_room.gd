extends Node2D

const INVENTORY_ITEM_PICKUP_SCENE := preload("res://scenes/items/InventoryItemPickup.tscn")
const REWARD_PICKUP_SCENE := preload("res://scenes/items/RewardPickup.tscn")

const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const TRANSITION_DELAY: float = 0.85
const SECOND_AREA_02_ELITE_DROP_ID := "second_area_02_crystal_hunter_life_flask_upgrade"
const SECOND_AREA_04_PASS_REWARD_ID := "second_area_04_mole_city_pass"

@export var level_id := ""
@export var previous_level_id := ""
@export var previous_scene_path := ""
@export var next_level_id := ""
@export var next_scene_path := ""
@export var room_title := "New area"

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var return_area: Area2D = $ReturnArea
@onready var next_area: Area2D = get_node_or_null("NextAreaArea") as Area2D
@onready var save_area: Area2D = get_node_or_null("SaveArea") as Area2D
@onready var death_zone: Area2D = $DeathZone
@onready var enemies: Node2D = get_node_or_null("Enemies") as Node2D

var _transitioning: bool = false
var _near_return: bool = false
var _near_next: bool = false
var _near_save: bool = false
var _remaining_enemies: int = 0
var _pass_reward_spawned: bool = false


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
	return_area.body_entered.connect(_on_return_area_body_entered)
	return_area.body_exited.connect(_on_return_area_body_exited)
	if next_area != null and not next_scene_path.is_empty():
		next_area.body_entered.connect(_on_next_area_body_entered)
		next_area.body_exited.connect(_on_next_area_body_exited)
	if save_area != null:
		save_area.body_entered.connect(_on_save_area_body_entered)
		save_area.body_exited.connect(_on_save_area_body_exited)
		if not PlayerProgress.get_save_point_data(_current_save_point_id()).is_empty():
			PlayerProgress.discover_save_point(_current_save_point_id())
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	_setup_enemies()
	hud.show_message(room_title, 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _near_save:
		_open_save_point_menu()
		get_viewport().set_input_as_handled()
	elif _near_next:
		_try_go_to_next_area()
		get_viewport().set_input_as_handled()
	elif _near_return:
		_try_return_to_previous_area()
		get_viewport().set_input_as_handled()


func _on_return_area_body_entered(body: Node2D) -> void:
	if _transitioning or body != player:
		return
	_near_return = true
	hud.show_message("Face the teleporter and press E", 1.8)


func _on_return_area_body_exited(body: Node2D) -> void:
	if body == player:
		_near_return = false


func _on_next_area_body_entered(body: Node2D) -> void:
	if _transitioning or body != player:
		return
	_near_next = true
	if _next_area_requires_clear() and _remaining_enemies > 0:
		hud.show_message("Defeat the room enemies first", 1.8)
		return
	hud.show_message("Face the teleporter and press E", 1.8)


func _on_next_area_body_exited(body: Node2D) -> void:
	if body == player:
		_near_next = false


func _try_return_to_previous_area() -> void:
	if _transitioning:
		return
	if previous_scene_path.is_empty() or previous_level_id.is_empty():
		hud.show_message("No return route", 1.4)
		return
	if not _is_player_facing_area(return_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(previous_level_id, PlayerProgress.SPAWN_EXIT)
	hud.show_message("Returning", TRANSITION_DELAY)
	call_deferred("_go_to_previous_area")


func _try_go_to_next_area() -> void:
	if _transitioning:
		return
	if next_area == null or next_scene_path.is_empty() or next_level_id.is_empty():
		return
	if _next_area_requires_clear() and _remaining_enemies > 0:
		hud.show_message("Defeat the room enemies first", 1.8)
		return
	if not _is_player_facing_area(next_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(next_level_id, PlayerProgress.SPAWN_START)
	hud.show_message("Next area ahead", TRANSITION_DELAY)
	call_deferred("_go_to_next_area")


func _on_death_zone_body_entered(body: Node2D) -> void:
	if body == player:
		hud.show_failure("You Fell")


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
	var save_point_id := _current_save_point_id()
	if PlayerProgress.get_save_point_data(save_point_id).is_empty():
		hud.show_message("This save point is inactive", 1.5)
		return
	_activate_current_bonfire()
	hud.show_save_point_menu("Save Point", PlayerProgress.get_save_point_destinations(save_point_id))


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


func _setup_enemies() -> void:
	_remaining_enemies = 0
	if enemies == null:
		return
	for enemy in enemies.get_children():
		if _enemy_defeat_persists(enemy):
			if _should_drop_elite_hp_item(enemy) and enemy is Node2D:
				var elite_drop_position := (enemy as Node2D).global_position + Vector2(0.0, -38.0)
				call_deferred("_spawn_elite_hp_drop", elite_drop_position)
			if _should_drop_mole_pass(enemy) and enemy is Node2D:
				var pass_drop_position := (enemy as Node2D).global_position + Vector2(0.0, -62.0)
				call_deferred("_spawn_mole_pass_reward", pass_drop_position)
			enemy.queue_free()
			continue
		if PlayerProgress.is_enemy_defeated_since_bonfire(level_id, enemy):
			enemy.queue_free()
			continue
		if enemy.has_signal("died"):
			_remaining_enemies += 1
			enemy.connect("died", Callable(self, "_on_enemy_died"))


func _on_enemy_died(_enemy) -> void:
	var soul_result: Dictionary
	if _is_crystal_hunter(_enemy):
		soul_result = PlayerProgress.grant_enemy_souls_once(level_id, _enemy, player.stats)
		PlayerProgress.set_world_flag(PlayerProgress.SECOND_AREA_02_CRYSTAL_HUNTER_DEFEATED_FLAG)
	elif _is_mole_boss(_enemy):
		soul_result = PlayerProgress.grant_enemy_souls_once(level_id, _enemy, player.stats)
	else:
		soul_result = PlayerProgress.grant_enemy_souls(level_id, _enemy, player.stats)
		PlayerProgress.mark_enemy_defeated_since_bonfire(level_id, _enemy)
	hud.show_progress_gain(soul_result)
	if _should_drop_elite_hp_item(_enemy):
		var drop_position := (_enemy as Node2D).global_position + Vector2(0.0, -38.0)
		call_deferred("_spawn_elite_hp_drop", drop_position)
	if _should_drop_mole_pass(_enemy):
		var pass_position := (_enemy as Node2D).global_position + Vector2(0.0, -62.0)
		call_deferred("_spawn_mole_pass_reward", pass_position)
	_remaining_enemies = max(0, _remaining_enemies - 1)
	if _remaining_enemies > 0:
		return
	PlayerProgress.mark_level_cleared(level_id)
	SoundManager.play_level_clear()
	if _next_area_requires_clear() and _near_next:
		hud.show_message("Face the teleporter and press E", 1.8)
	elif _next_area_requires_clear():
		hud.show_message("Path opened", 1.8)
	else:
		hud.show_message("Room cleared", 1.8)


func _should_drop_elite_hp_item(enemy: Node) -> bool:
	if level_id != "second_area_02":
		return false
	if not _is_crystal_hunter(enemy):
		return false
	return not PlayerProgress.is_pickup_claimed(SECOND_AREA_02_ELITE_DROP_ID)


func _spawn_elite_hp_drop(drop_position: Vector2) -> void:
	if PlayerProgress.is_pickup_claimed(SECOND_AREA_02_ELITE_DROP_ID):
		return
	var item_pickup = INVENTORY_ITEM_PICKUP_SCENE.instantiate()
	item_pickup.set("pickup_id", SECOND_AREA_02_ELITE_DROP_ID)
	item_pickup.set("item_id", PlayerProgress.ITEM_HP_DRAUGHT)
	item_pickup.set("count", 1)
	add_child(item_pickup)
	if item_pickup is Node2D:
		(item_pickup as Node2D).global_position = drop_position
	item_pickup.connect("picked_up", Callable(self, "_on_inventory_item_picked_up"))
	item_pickup.connect("pickup_failed", Callable(self, "_on_inventory_item_pickup_failed"))


func _on_inventory_item_picked_up(_item_id: String, count: int, item_name: String) -> void:
	if PlayerProgress.is_flask_upgrade_item(_item_id):
		hud.show_reward_change("%s +%d" % [item_name, count], "Max uses increased. Bonfires refill it.", 2.8)
	else:
		hud.show_message("Picked up: %s x%d" % [item_name, count], 2.0)


func _on_inventory_item_pickup_failed(message: String) -> void:
	hud.show_message(message, 1.6)


func _should_drop_mole_pass(enemy: Node) -> bool:
	if level_id != "second_area_04":
		return false
	if not _is_mole_boss(enemy):
		return false
	return not PlayerProgress.is_reward_claimed(SECOND_AREA_04_PASS_REWARD_ID)


func _enemy_defeat_persists(enemy: Node) -> bool:
	if enemy == null:
		return false
	if _is_crystal_hunter(enemy):
		return PlayerProgress.is_world_flag_set(PlayerProgress.SECOND_AREA_02_CRYSTAL_HUNTER_DEFEATED_FLAG)
	if _is_mole_boss(enemy):
		return PlayerProgress.is_level_cleared(level_id)
	return false


func _is_crystal_hunter(enemy: Node) -> bool:
	return level_id == "second_area_02" and enemy != null and String(enemy.name) == "CrystalHunter"


func _is_mole_boss(enemy: Node) -> bool:
	return level_id == "second_area_04" and enemy != null and String(enemy.name) == "BossMole"


func _spawn_mole_pass_reward(drop_position: Vector2) -> void:
	if _pass_reward_spawned or PlayerProgress.is_reward_claimed(SECOND_AREA_04_PASS_REWARD_ID):
		return
	_pass_reward_spawned = true
	var reward_pickup = REWARD_PICKUP_SCENE.instantiate()
	add_child(reward_pickup)
	if reward_pickup is Node2D:
		(reward_pickup as Node2D).global_position = drop_position
	reward_pickup.set("reward_id", SECOND_AREA_04_PASS_REWARD_ID)
	reward_pickup.set("reward_name", "City Pass")
	reward_pickup.set("unlock_world_flag_id", PlayerProgress.MOLE_PASS_FLAG)
	reward_pickup.connect("picked_up", Callable(self, "_on_mole_pass_picked_up"))
	hud.show_message("City Pass appeared", 2.0)


func _on_mole_pass_picked_up(newly_claimed: bool, summary: String) -> void:
	if newly_claimed:
		hud.show_reward_change("City Pass Acquired", summary, 3.2)
	else:
		hud.show_message("City Pass already acquired", 1.6)


func _restart_level() -> void:
	get_tree().paused = false
	SoundManager.play_restart()
	PlayerProgress.prepare_checkpoint_respawn()
	get_tree().call_deferred("change_scene_to_file", PlayerProgress.get_checkpoint_scene_path())


func _pause_level() -> void:
	get_tree().paused = true


func _resume_level() -> void:
	get_tree().paused = false


func _go_to_previous_area() -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(previous_scene_path)


func _go_to_next_area() -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(next_scene_path)


func _go_to_save_point(scene_path: String) -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	if not scene_path.is_empty():
		get_tree().change_scene_to_file(scene_path)


func _activate_current_bonfire() -> void:
	var save_point_id := _current_save_point_id()
	PlayerProgress.discover_save_point(save_point_id)
	var scene_path := String(get_tree().current_scene.scene_file_path)
	PlayerProgress.activate_bonfire(player.stats, scene_path, level_id, PlayerProgress.SPAWN_SAVE, false)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _get_player_spawn_position() -> Vector2:
	var spawn_id := PlayerProgress.consume_next_level_spawn(level_id)
	if spawn_id == PlayerProgress.SPAWN_SAVE and save_area != null:
		return save_area.global_position + Vector2(82.0, 34.0)
	if spawn_id == PlayerProgress.SPAWN_EXIT and next_area != null:
		return next_area.global_position + Vector2(92.0, 34.0)
	return player_spawn.global_position


func _current_save_point_id() -> String:
	return level_id


func _next_area_requires_clear() -> bool:
	return next_level_id in ["second_area_04"]


func _is_player_facing_area(area: Area2D) -> bool:
	var direction_to_area := area.global_position.x - player.global_position.x
	return absf(direction_to_area) <= 18.0 or direction_to_area * float(player.facing_dir) > 0.0
