extends Node2D

const LEVEL_ID := "demo_hub"
const PREVIOUS_LEVEL_ID := "level_01"
const PREVIOUS_LEVEL_SCENE := "res://scenes/levels/Level01.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const TRANSITION_DELAY: float = 0.85

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var return_area: Area2D = $ReturnArea
@onready var death_zone: Area2D = $DeathZone

var _transitioning: bool = false
var _near_return: bool = false


func _ready() -> void:
	player.global_position = _get_player_spawn_position()
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	return_area.body_entered.connect(_on_return_area_body_entered)
	return_area.body_exited.connect(_on_return_area_body_exited)
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	hud.show_message("Demo hub", 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _near_return:
		_try_return_to_level_01()
		get_viewport().set_input_as_handled()


func _on_return_area_body_entered(body: Node2D) -> void:
	if _transitioning or body != player:
		return
	_near_return = true
	hud.show_message("Face the teleporter and press E", 1.8)


func _on_return_area_body_exited(body: Node2D) -> void:
	if body == player:
		_near_return = false


func _try_return_to_level_01() -> void:
	if _transitioning:
		return
	if not _is_player_facing_area(return_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(PREVIOUS_LEVEL_ID, PlayerProgress.SPAWN_SECRET)
	hud.show_message("Returning to Area 1", TRANSITION_DELAY)
	call_deferred("_go_to_previous_level")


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


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _get_player_spawn_position() -> Vector2:
	PlayerProgress.consume_next_level_spawn(LEVEL_ID)
	return player_spawn.global_position


func _is_player_facing_area(area: Area2D) -> bool:
	var direction_to_area := area.global_position.x - player.global_position.x
	return absf(direction_to_area) <= 18.0 or direction_to_area * float(player.facing_dir) > 0.0
