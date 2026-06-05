extends Node2D

const REWARD_PICKUP_SCENE := preload("res://scenes/items/RewardPickup.tscn")
const BOSS_REWARD_ID := "level_02_boss_reward"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var death_zone: Area2D = $DeathZone
@onready var boss: Node = $BossToad

var _completed: bool = false
var _reward_spawned: bool = false
var _pending_reward_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	player.global_position = player_spawn.global_position
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	boss.died.connect(_on_boss_died)
	hud.show_message("Boss room", 1.6)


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


func _on_boss_died(_boss) -> void:
	if _completed:
		return
	_completed = true
	SoundManager.play_level_clear()
	hud.show_message("Boss defeated", 2.0)
	hud.show_completion("Congratulations! Game Clear!")
	if _boss is Node2D:
		_pending_reward_position = (_boss as Node2D).global_position + Vector2(0.0, -62.0)
	else:
		_pending_reward_position = player.global_position + Vector2(48.0, -24.0)
	call_deferred("_spawn_boss_reward")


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
	reward_pickup.set("max_hp_bonus", 10)
	reward_pickup.set("max_mp_bonus", 10)
	reward_pickup.set("attack_bonus", 3)
	reward_pickup.set("defense_bonus", 1)
	reward_pickup.set("mp_regen_bonus", 0.0)
	reward_pickup.connect("picked_up", Callable(self, "_on_boss_reward_picked_up"))
	hud.show_message("Boss reward appeared", 2.0)


func _on_boss_reward_picked_up(newly_claimed: bool, summary: String) -> void:
	hud.refresh_stats_panel()
	if newly_claimed:
		hud.show_reward_change("Boss Reward Acquired", summary, 3.2)
	else:
		hud.show_message("Boss reward already claimed", 2.0)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
