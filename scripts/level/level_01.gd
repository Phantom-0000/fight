extends Node2D

const REWARD_PICKUP_SCENE := preload("res://scenes/items/RewardPickup.tscn")
const LEVEL_REWARD_ID := "level_01_clear_reward"
const NEXT_LEVEL_SCENE := "res://scenes/levels/Level02.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const NEXT_LEVEL_DELAY: float = 1.25

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var goal_area: Area2D = $GoalArea
@onready var death_zone: Area2D = $DeathZone
@onready var reward_spawn: Marker2D = $RewardSpawn
@onready var enemies: Node2D = $Enemies

var _completed: bool = false
var _remaining_enemies: int = 0
var _reward_spawned: bool = false
var _reward_claimed: bool = false


func _ready() -> void:
	player.global_position = player_spawn.global_position
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	goal_area.body_entered.connect(_on_goal_body_entered)
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	_reward_claimed = false
	_setup_enemies()


func _on_goal_body_entered(body: Node2D) -> void:
	if _completed or body != player:
		return
	if _remaining_enemies > 0:
		hud.show_message("Defeat all enemies first", 1.8)
		return
	if not _reward_claimed:
		hud.show_message("Claim the reward before leaving", 1.8)
		return
	_completed = true
	SoundManager.play_level_clear()
	hud.show_message("Boss room ahead", NEXT_LEVEL_DELAY)
	call_deferred("_go_to_next_level")


func _on_death_zone_body_entered(body: Node2D) -> void:
	if body == player:
		hud.show_failure("You Fell")


func _restart_level() -> void:
	get_tree().paused = false
	SoundManager.play_restart()
	get_tree().call_deferred("reload_current_scene")


func _pause_level() -> void:
	get_tree().paused = true


func _resume_level() -> void:
	get_tree().paused = false


func _go_to_next_level() -> void:
	await get_tree().create_timer(NEXT_LEVEL_DELAY).timeout
	get_tree().change_scene_to_file(NEXT_LEVEL_SCENE)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _setup_enemies() -> void:
	_remaining_enemies = 0
	for enemy in enemies.get_children():
		if enemy.has_signal("died"):
			_remaining_enemies += 1
			enemy.connect("died", Callable(self, "_on_enemy_died"))
	if _remaining_enemies <= 0:
		call_deferred("_spawn_reward")


func _on_enemy_died(_enemy) -> void:
	_remaining_enemies = max(0, _remaining_enemies - 1)
	if _remaining_enemies <= 0:
		call_deferred("_spawn_reward")


func _spawn_reward() -> void:
	if _reward_spawned:
		return
	_reward_spawned = true
	var reward_pickup = REWARD_PICKUP_SCENE.instantiate()
	add_child(reward_pickup)
	if reward_pickup is Node2D:
		(reward_pickup as Node2D).global_position = reward_spawn.global_position
	reward_pickup.set("reward_id", LEVEL_REWARD_ID)
	reward_pickup.connect("picked_up", Callable(self, "_on_reward_picked_up"))
	hud.show_message("Reward appeared near the goal", 2.0)


func _on_reward_picked_up(newly_claimed: bool, summary: String) -> void:
	_reward_claimed = true
	hud.refresh_stats_panel()
	if newly_claimed:
		hud.show_reward_change("Reward Acquired", summary, 3.2)
	else:
		hud.show_message("Reward already claimed", 2.0)
