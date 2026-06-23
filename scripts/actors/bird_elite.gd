class_name BirdElite
extends CharacterBody2D

signal died(enemy)

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")
const DamageInfo := preload("res://scripts/combat/damage_info.gd")

enum State {
	IDLE,
	CHASE,
	FAN_WINDUP,
	FAN_ACTIVE,
	TAKEOFF,
	DIVE_WINDUP,
	DIVE,
	RECOVER,
	DEAD,
}

@export var max_hp: int = 260
@export var soul_reward: int = 1200
@export var attack: int = 18
@export var defense: int = 4
@export var walk_speed: float = 115.0
@export var attack_cooldown: float = 0.95
@export var gravity: float = 980.0
@export var arena_left: float = 160.0
@export var arena_right: float = 1260.0
@export var fan_windup: float = 0.9
@export var fan_range: float = 188.0
@export var fan_half_angle: float = 0.95
@export var takeoff_time: float = 0.36
@export var takeoff_velocity: float = 590.0
@export var dive_windup: float = 0.72
@export var dive_speed: float = 640.0
@export var dive_radius: float = 112.0

@onready var stats: CombatStats = $Stats
@onready var visual = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health_bar: ProgressBar = $HealthBar

var state := State.IDLE
var facing_dir: int = -1

var _attack_cooldown_timer: float = 0.55
var _action_timer: float = 0.0
var _attack_index: int = 0
var _dive_target: Vector2 = Vector2.ZERO
var _dive_safety_timer: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	floor_snap_length = 8.0
	stats.configure(max_hp, 0, attack, defense, walk_speed, 0.0, attack_cooldown, 0.12, 330.0)
	stats.died.connect(_die)
	stats.hp_changed.connect(_on_hp_changed)
	hurtbox.faction = "enemy"
	visual.set_pose("idle", facing_dir)
	_on_hp_changed(stats.hp, stats.max_hp)
	queue_redraw()


func _physics_process(delta: float) -> void:
	_attack_cooldown_timer = max(0.0, _attack_cooldown_timer - delta)

	if state != State.DIVE_WINDUP and state != State.DEAD:
		if not is_on_floor():
			velocity.y += gravity * delta
		elif velocity.y > 0.0:
			velocity.y = 0.0

	match state:
		State.DEAD:
			velocity = Vector2.ZERO
		State.FAN_WINDUP:
			_tick_fan_windup(delta)
		State.FAN_ACTIVE:
			_tick_fan_active(delta)
		State.TAKEOFF:
			_tick_takeoff(delta)
		State.DIVE_WINDUP:
			_tick_dive_windup(delta)
		State.DIVE:
			_tick_dive(delta)
		State.RECOVER:
			_tick_recover(delta)
		_:
			_tick_idle_or_chase()

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left, arena_right)

	if state == State.DIVE and (_dive_safety_timer <= 0.0 or is_on_floor()):
		_land_dive()

	queue_redraw()


func receive_hit(raw_info: Variant) -> void:
	var info := DamageInfo.from_variant(raw_info)
	var damage_info := info.to_dictionary()
	if state == State.DEAD:
		return

	var actual_damage := stats.take_damage(int(damage_info.get("damage", 0)))
	if actual_damage > 0:
		FeedbackUtil.spawn_text(self, "%d" % actual_damage, Color(1.0, 0.12, 0.08, 1.0), Vector2(0.0, -112.0))
		visual.flash_hit()
		SoundManager.play_hit()


func _tick_idle_or_chase() -> void:
	var player := _get_player()
	if player == null:
		state = State.IDLE
		velocity.x = 0.0
		visual.set_pose("idle", facing_dir)
		return

	_face_player(player)
	var distance_x := absf(player.global_position.x - global_position.x)
	var distance_y := absf(player.global_position.y - global_position.y)

	if _attack_cooldown_timer <= 0.0:
		if distance_x <= fan_range * 0.95 and distance_y <= 120.0 and _attack_index % 2 == 0:
			_attack_index += 1
			_start_fan_attack(player)
			return
		_attack_index += 1
		_start_dive_attack(player)
		return

	if distance_x > 235.0:
		state = State.CHASE
		velocity.x = float(facing_dir) * walk_speed
		visual.set_pose("walk", facing_dir)
	else:
		state = State.IDLE
		velocity.x = 0.0
		visual.set_pose("idle", facing_dir)


func _start_fan_attack(player: Node2D) -> void:
	_face_player(player)
	state = State.FAN_WINDUP
	velocity.x = 0.0
	_action_timer = fan_windup
	visual.set_pose("fan_windup", facing_dir)
	SoundManager.play_aoe_cast()


func _tick_fan_windup(delta: float) -> void:
	velocity.x = 0.0
	_action_timer -= delta
	if _action_timer <= 0.0:
		_apply_fan_damage()
		_action_timer = 0.24
		state = State.FAN_ACTIVE
		visual.set_pose("fan_attack", facing_dir)
		SoundManager.play_enemy_attack()


func _tick_fan_active(delta: float) -> void:
	velocity.x = 0.0
	_action_timer -= delta
	if _action_timer <= 0.0:
		_action_timer = 0.38
		state = State.RECOVER
		visual.set_pose("recover", facing_dir)


func _start_dive_attack(player: Node2D) -> void:
	_face_player(player)
	state = State.TAKEOFF
	velocity.x = 0.0
	velocity.y = -takeoff_velocity
	_action_timer = takeoff_time
	_dive_target = player.global_position
	visual.set_pose("takeoff", facing_dir)
	SoundManager.play_aoe_cast()


func _tick_takeoff(delta: float) -> void:
	velocity.x = 0.0
	_action_timer -= delta
	if _action_timer <= 0.0:
		state = State.DIVE_WINDUP
		_action_timer = dive_windup
		velocity = Vector2.ZERO
		visual.set_pose("dive_windup", facing_dir)


func _tick_dive_windup(delta: float) -> void:
	velocity = Vector2.ZERO
	var player := _get_player()
	if player != null:
		_face_player(player)
		_dive_target = player.global_position
	_action_timer -= delta
	if _action_timer <= 0.0:
		var direction := (_dive_target - global_position).normalized()
		if direction.length_squared() < 0.01:
			direction = Vector2(float(facing_dir), 1.0).normalized()
		velocity = direction * dive_speed
		_dive_safety_timer = 1.2
		state = State.DIVE
		visual.set_pose("dive", facing_dir)


func _tick_dive(delta: float) -> void:
	_dive_safety_timer -= delta
	visual.set_pose("dive", facing_dir)


func _land_dive() -> void:
	if state != State.DIVE:
		return
	velocity = Vector2.ZERO
	_apply_dive_damage()
	FeedbackUtil.spawn_text(self, "Dive", Color(1.0, 0.82, 0.28, 1.0), Vector2(0.0, -122.0))
	SoundManager.play_aoe_burst()
	_action_timer = 0.44
	state = State.RECOVER
	visual.set_pose("recover", facing_dir)


func _tick_recover(delta: float) -> void:
	velocity.x = 0.0
	_action_timer -= delta
	if _action_timer <= 0.0:
		_attack_cooldown_timer = attack_cooldown
		state = State.CHASE


func _apply_fan_damage() -> void:
	var origin := global_position + Vector2(18.0 * facing_dir, -38.0)
	var forward := Vector2(float(facing_dir), 0.0)
	var required_dot := cos(fan_half_angle)
	for target in get_tree().get_nodes_in_group("player"):
		if not target is Node2D:
			continue
		if target.has_method("is_alive") and not target.call("is_alive"):
			continue

		var target_center := (target as Node2D).global_position + Vector2(0.0, -24.0)
		var to_target := target_center - origin
		if to_target.length() > fan_range:
			continue
		var direction := to_target.normalized()
		if direction.dot(forward) < required_dot:
			continue

		var info := DamageInfo.new()
		info.source = self
		info.faction = "enemy"
		info.damage = stats.attack + 8
		info.knockback_direction = forward
		info.knockback_force = stats.knockback_force + 50.0
		info.hit_stun_time = stats.hit_stun_time + 0.1
		target.call("receive_hit", info)


func _apply_dive_damage() -> void:
	var origin := global_position + Vector2(0.0, -20.0)
	for target in get_tree().get_nodes_in_group("player"):
		if not target is Node2D:
			continue
		if target.has_method("is_alive") and not target.call("is_alive"):
			continue

		var target_center := (target as Node2D).global_position + Vector2(0.0, -24.0)
		if origin.distance_to(target_center) > dive_radius:
			continue
		var direction := (target_center - origin).normalized()
		if direction.length_squared() < 0.01:
			direction = Vector2(float(facing_dir), 0.0)

		var info := DamageInfo.new()
		info.source = self
		info.faction = "enemy"
		info.damage = stats.attack + 12
		info.knockback_direction = direction
		info.knockback_force = stats.knockback_force + 90.0
		info.hit_stun_time = stats.hit_stun_time + 0.16
		target.call("receive_hit", info)


func _draw() -> void:
	if state == State.FAN_WINDUP or state == State.FAN_ACTIVE:
		_draw_fan_indicator()
	if state == State.DIVE_WINDUP or state == State.DIVE:
		_draw_dive_indicator()


func _draw_fan_indicator() -> void:
	var alpha := 0.18 if state == State.FAN_WINDUP else 0.32
	var ring_alpha := 0.68 if state == State.FAN_WINDUP else 0.9
	var origin := Vector2(18.0 * facing_dir, -38.0)
	var base_angle := 0.0 if facing_dir > 0 else PI
	var points := PackedVector2Array([origin])
	var segments := 18
	for index in range(segments + 1):
		var t := float(index) / float(segments)
		var angle := base_angle - fan_half_angle + fan_half_angle * 2.0 * t
		points.append(origin + Vector2(cos(angle), sin(angle)) * fan_range)
	draw_colored_polygon(points, Color(1.0, 0.18, 0.08, alpha))
	draw_arc(origin, fan_range, base_angle - fan_half_angle, base_angle + fan_half_angle, segments, Color(1.0, 0.88, 0.38, ring_alpha), 4.0)


func _draw_dive_indicator() -> void:
	var local_target := _dive_target - global_position + Vector2(0.0, -18.0)
	var fill_alpha := 0.16 if state == State.DIVE_WINDUP else 0.28
	draw_circle(local_target, dive_radius, Color(1.0, 0.16, 0.08, fill_alpha))
	draw_arc(local_target, dive_radius, 0.0, TAU, 72, Color(1.0, 0.86, 0.34, 0.82), 4.0)


func _face_player(player: Node2D) -> void:
	var delta_x := player.global_position.x - global_position.x
	if absf(delta_x) > 3.0:
		facing_dir = -1 if delta_x < 0.0 else 1


func _get_player() -> Node2D:
	var player = get_tree().get_first_node_in_group("player")
	if player is Node2D and player.has_method("is_alive") and player.call("is_alive"):
		return player as Node2D
	return null


func _on_hp_changed(current: int, maximum: int) -> void:
	if health_bar == null:
		return
	health_bar.max_value = maximum
	health_bar.value = current
	health_bar.visible = current > 0


func _die() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	velocity = Vector2.ZERO
	collision_shape.set_deferred("disabled", true)
	hurtbox.set_deferred("monitorable", false)
	hurtbox.set_deferred("monitoring", false)
	health_bar.hide()
	visual.set_pose("dead", facing_dir)
	FeedbackUtil.spawn_text(self, "Elite Down", Color(0.85, 0.95, 0.78, 1.0), Vector2(0.0, -118.0))
	SoundManager.play_enemy_down()
	died.emit(self)
	set_physics_process(false)
