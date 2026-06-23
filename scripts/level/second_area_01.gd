extends Node2D

const LEVEL_ID := "second_area_01"
const BOSS_LEVEL_ID := "level_03"
const BOSS_LEVEL_SCENE := "res://scenes/levels/Level03.tscn"
const NEXT_LEVEL_ID := "second_area_02"
const NEXT_LEVEL_SCENE := "res://scenes/levels/SecondArea02.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const TRANSITION_DELAY: float = 0.85
const LEVEL_CLEAR_MESSAGE := "Area 2-1 cleared"

@onready var player: Player = $Player
@onready var player_spawn: Marker2D = $PlayerSpawn
@onready var hud = $HUD
@onready var return_area: Area2D = $ReturnArea
@onready var next_area: Area2D = $NextAreaArea
@onready var death_zone: Area2D = $DeathZone
@onready var enemies: Node2D = $Enemies

var _transitioning: bool = false
var _near_return: bool = false
var _near_next: bool = false
var _remaining_enemies: int = 0


func _ready() -> void:
	player.global_position = _get_player_spawn_position()
	hud.bind_player(player)
	hud.restart_requested.connect(_restart_level)
	hud.pause_requested.connect(_pause_level)
	hud.resume_requested.connect(_resume_level)
	hud.main_menu_requested.connect(_go_to_main_menu)
	return_area.body_entered.connect(_on_return_area_body_entered)
	return_area.body_exited.connect(_on_return_area_body_exited)
	next_area.body_entered.connect(_on_next_area_body_entered)
	next_area.body_exited.connect(_on_next_area_body_exited)
	death_zone.body_entered.connect(_on_death_zone_body_entered)
	_setup_enemies()
	if PlayerProgress.is_level_cleared(LEVEL_ID):
		hud.show_message("Area 2-1", 1.4)
	else:
		hud.show_message("Area 2-1", 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _near_next:
		_try_go_to_next_area()
		get_viewport().set_input_as_handled()
	elif _near_return:
		_try_return_to_boss_room()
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
	hud.show_message("Face the teleporter and press E", 1.8)


func _on_next_area_body_exited(body: Node2D) -> void:
	if body == player:
		_near_next = false


func _try_return_to_boss_room() -> void:
	if _transitioning:
		return
	if not _is_player_facing_area(return_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(BOSS_LEVEL_ID, PlayerProgress.SPAWN_BOSS_RIGHT)
	hud.show_message("Returning to boss room", TRANSITION_DELAY)
	call_deferred("_go_to_boss_room")


func _try_go_to_next_area() -> void:
	if _transitioning:
		return
	if not _is_player_facing_area(next_area):
		hud.show_message("Face the teleporter and press E", 1.4)
		return
	_transitioning = true
	PlayerProgress.set_next_level_spawn(NEXT_LEVEL_ID, PlayerProgress.SPAWN_START)
	hud.show_message("Area 2-2 ahead", TRANSITION_DELAY)
	call_deferred("_go_to_next_area")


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


func _go_to_boss_room() -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(BOSS_LEVEL_SCENE)


func _go_to_next_area() -> void:
	await get_tree().create_timer(TRANSITION_DELAY).timeout
	PlayerProgress.capture_stats(player.stats)
	get_tree().change_scene_to_file(NEXT_LEVEL_SCENE)


func _go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _get_player_spawn_position() -> Vector2:
	var spawn_id := PlayerProgress.consume_next_level_spawn(LEVEL_ID)
	if spawn_id == PlayerProgress.SPAWN_EXIT:
		return next_area.global_position + Vector2(92.0, 34.0)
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


func _on_enemy_died(_enemy) -> void:
	PlayerProgress.mark_enemy_defeated_since_bonfire(LEVEL_ID, _enemy)
	var soul_result := PlayerProgress.grant_enemy_souls(LEVEL_ID, _enemy, player.stats)
	hud.show_progress_gain(soul_result)
	_remaining_enemies = max(0, _remaining_enemies - 1)
	if _remaining_enemies > 0:
		return
	PlayerProgress.mark_level_cleared(LEVEL_ID)
	SoundManager.play_level_clear()
	if _near_next:
		hud.show_message("Face the teleporter and press E", 1.8)
	else:
		hud.show_message(LEVEL_CLEAR_MESSAGE, 2.0)


func _is_player_facing_area(area: Area2D) -> bool:
	var direction_to_area := area.global_position.x - player.global_position.x
	return absf(direction_to_area) <= 18.0 or direction_to_area * float(player.facing_dir) > 0.0
