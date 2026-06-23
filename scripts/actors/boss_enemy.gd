class_name BossEnemy
extends CharacterBody2D

signal died(enemy)

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")
const DamageInfo := preload("res://scripts/combat/damage_info.gd")
const BOSS_BULLET_SCENE := preload("res://scenes/attacks/BossBullet.tscn")
const ENEMY_AOE_SCENE := preload("res://scenes/attacks/EnemyAoe.tscn")

const ATTACK_BULLET := 0
const ATTACK_AOE := 1
const ATTACK_SMASH := 2

enum State {
	IDLE,
	CHASE,
	BULLET,
	AOE,
	SMASH_WINDUP,
	SMASH_LEAP,
	RECOVER,
	DEAD,
}

@export var max_hp: int = 520
@export var soul_reward: int = 3000
@export var attack: int = 18
@export var defense: int = 4
@export var walk_speed: float = 95.0
@export var attack_cooldown: float = 0.95
@export var gravity: float = 980.0
@export var activation_y: float = 420.0
@export var activation_x: float = 310.0
@export var arena_left: float = 220.0
@export var arena_right: float = 1660.0
@export var close_attack_range: float = 260.0
@export var preferred_attack_repeat_limit: int = 2
@export_range(0.0, 1.0, 0.01) var close_bullet_chance: float = 0.12
@export_range(0.0, 1.0, 0.01) var close_smash_chance: float = 0.22
@export_range(0.0, 1.0, 0.01) var far_smash_chance: float = 0.22
@export var bullet_windup: float = 0.58
@export var bullet_interval: float = 0.24
@export var bullet_speed: float = 390.0
@export var aoe_windup: float = 1.2
@export var aoe_radius: float = 150.0
@export var smash_windup: float = 0.72
@export var smash_jump_velocity: float = 610.0
@export var smash_horizontal_speed: float = 355.0
@export var smash_radius: float = 112.0
@export var phase_one_smash_escape_distance: float = 430.0
@export var phase_one_smash_edge_buffer: float = 180.0
@export var phase_two_smash_prediction_time: float = 0.16
@export var phase_two_aoe_windup_multiplier: float = 0.5
@export var phase_two_damage_multiplier: float = 1.5
@export var phase_two_bullet_windup: float = 0.58
@export var phase_two_bullet_radius: float = 56.0
@export var phase_two_smash_radius: float = 224.0

@onready var stats: CombatStats = $Stats
@onready var visual: Node2D = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var health_bar: ProgressBar = $HealthBar

var state := State.IDLE
var facing_dir: int = -1

var _attack_cooldown_timer: float = 0.6
var _action_timer: float = 0.0
var _bullet_shots_remaining: int = 0
var _last_attack_kind: int = -1
var _same_attack_count: int = 0
var _active_aoe: Node2D = null
var _smash_target_x: float = 0.0
var _smash_leap_direction: float = -1.0
var _smash_min_air_timer: float = 0.0
var _phase_two: bool = false


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	floor_snap_length = 8.0

	stats.configure(max_hp, 0, attack, defense, walk_speed, 0.0, attack_cooldown, 0.12, 330.0)
	stats.died.connect(_die)
	stats.hp_changed.connect(_on_hp_changed)

	hurtbox.faction = "enemy"
	_sync_smash_indicator_radius()
	visual.set_pose("idle", facing_dir)
	_on_hp_changed(stats.hp, stats.max_hp)


func _physics_process(delta: float) -> void:
	_attack_cooldown_timer = max(0.0, _attack_cooldown_timer - delta)

	if not is_on_floor():
		velocity.y += gravity * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

	match state:
		State.DEAD:
			velocity = Vector2.ZERO
		State.BULLET:
			_tick_bullet_attack(delta)
		State.AOE:
			_tick_aoe_attack()
		State.SMASH_WINDUP:
			_tick_smash_windup(delta)
		State.SMASH_LEAP:
			_tick_smash_leap(delta)
		State.RECOVER:
			_tick_recover(delta)
		_:
			_tick_idle_or_chase()

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left, arena_right)


func receive_hit(raw_info: Variant) -> void:
	var info := DamageInfo.from_variant(raw_info)
	var damage_info := info.to_dictionary()
	if state == State.DEAD:
		return

	var actual_damage := stats.take_damage(int(damage_info.get("damage", 0)))
	if actual_damage > 0:
		FeedbackUtil.spawn_text(self, "%d" % actual_damage, Color(1.0, 0.12, 0.08, 1.0), Vector2(0.0, -116.0))
		visual.flash_hit()
		SoundManager.play_hit()


func _tick_idle_or_chase() -> void:
	var player = _get_player()
	if player == null or not _player_is_in_arena(player):
		state = State.IDLE
		velocity.x = 0.0
		visual.set_pose("idle", facing_dir)
		return

	_face_player(player)
	if _attack_cooldown_timer <= 0.0:
		_start_next_attack(player)
		return

	var distance_x := absf(player.global_position.x - global_position.x)
	if distance_x > 260.0:
		state = State.CHASE
		velocity.x = float(facing_dir) * walk_speed
	else:
		state = State.IDLE
		velocity.x = 0.0
	visual.set_pose("walk" if absf(velocity.x) > 1.0 else "idle", facing_dir)


func _start_next_attack(player: Node2D) -> void:
	var distance_x := absf(player.global_position.x - global_position.x)
	var attack_kind := _choose_attack_kind(distance_x)
	_remember_attack(attack_kind)
	match attack_kind:
		ATTACK_BULLET:
			_start_bullet_attack(player)
		ATTACK_AOE:
			_start_aoe_attack()
		_:
			_start_smash_attack(player)


func _choose_attack_kind(distance_x: float) -> int:
	if distance_x <= close_attack_range:
		var bullet_weight := clampf(close_bullet_chance, 0.0, 0.45)
		var smash_weight := clampf(close_smash_chance, bullet_weight + 0.01, 0.65)
		var aoe_weight := maxf(0.05, 1.0 - bullet_weight - smash_weight)
		return _choose_weighted_attack(
			[ATTACK_AOE, ATTACK_SMASH, ATTACK_BULLET],
			[aoe_weight, smash_weight, bullet_weight]
		)

	return _choose_weighted_attack(
		[ATTACK_BULLET, ATTACK_SMASH],
		[1.0 - far_smash_chance, far_smash_chance]
	)


func _choose_weighted_attack(kinds: Array, weights: Array) -> int:
	var total_weight := 0.0
	for index in range(kinds.size()):
		if _should_skip_repeated_attack(int(kinds[index]), kinds.size()):
			continue
		total_weight += maxf(0.0, float(weights[index]))

	if total_weight <= 0.0:
		for kind in kinds:
			if int(kind) != _last_attack_kind:
				return int(kind)
		return int(kinds[0])

	var roll := randf() * total_weight
	for index in range(kinds.size()):
		var kind := int(kinds[index])
		if _should_skip_repeated_attack(kind, kinds.size()):
			continue
		roll -= maxf(0.0, float(weights[index]))
		if roll <= 0.0:
			return kind
	return int(kinds[0])


func _should_skip_repeated_attack(attack_kind: int, option_count: int) -> bool:
	return option_count > 1 and attack_kind == _last_attack_kind and _same_attack_count >= preferred_attack_repeat_limit


func _remember_attack(attack_kind: int) -> void:
	if attack_kind == _last_attack_kind:
		_same_attack_count += 1
	else:
		_last_attack_kind = attack_kind
		_same_attack_count = 1


func _start_bullet_attack(player: Node2D) -> void:
	_face_player(player)
	state = State.BULLET
	velocity.x = 0.0
	_action_timer = _current_bullet_windup()
	_bullet_shots_remaining = 1 if _phase_two else 2
	visual.set_pose("spit_charge", facing_dir)
	SoundManager.play_enemy_attack()


func _tick_bullet_attack(delta: float) -> void:
	velocity.x = 0.0
	_action_timer -= delta
	if _action_timer > 0.0:
		if _bullet_shots_remaining > 0:
			visual.set_pose("spit_charge", facing_dir)
		return

	if _bullet_shots_remaining > 0:
		_fire_bullet()
		_bullet_shots_remaining -= 1
		_action_timer = bullet_interval if _bullet_shots_remaining > 0 else 0.28
		visual.set_pose("spit", facing_dir)
		return

	_finish_attack()


func _fire_bullet() -> void:
	var player = _get_player()
	if player != null:
		_face_player(player)

	var origin := global_position + Vector2(50.0 * facing_dir, -52.0)
	var target := origin + Vector2(240.0 * facing_dir, 0.0)
	if player != null:
		target = player.global_position + Vector2(0.0, -30.0)
	var direction := (target - origin).normalized()

	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	var bullet = BOSS_BULLET_SCENE.instantiate() as Area2D
	parent.add_child(bullet)
	if _phase_two:
		bullet.call(
			"setup",
			self,
			origin,
			direction,
			stats.attack * 2,
			bullet_speed * 0.82,
			stats.knockback_force + 90.0,
			stats.hit_stun_time + 0.12,
			phase_two_bullet_radius,
			Color(1.0, 0.12, 0.08, 0.78),
			Color(1.0, 0.72, 0.48, 0.88),
			Color(1.0, 0.22, 0.08, 0.26)
		)
	else:
		bullet.call("setup", self, origin, direction, stats.attack, bullet_speed, stats.knockback_force, stats.hit_stun_time)
	SoundManager.play_enemy_attack()


func _start_aoe_attack() -> void:
	state = State.AOE
	velocity.x = 0.0
	visual.set_pose("cast", facing_dir)
	SoundManager.play_aoe_cast()

	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	var aoe = ENEMY_AOE_SCENE.instantiate() as Node2D
	parent.add_child(aoe)
	aoe.global_position = global_position + Vector2(0.0, -18.0)
	aoe.call("setup", self, aoe_radius, _phase_damage(stats.attack + 8), stats.knockback_force + 60.0, stats.hit_stun_time + 0.12, _current_aoe_windup())
	aoe.connect("detonated", Callable(self, "_on_aoe_detonated"))
	_active_aoe = aoe


func _tick_aoe_attack() -> void:
	velocity.x = 0.0
	visual.set_pose("cast", facing_dir)
	if _active_aoe == null or not is_instance_valid(_active_aoe):
		_finish_attack()


func _on_aoe_detonated() -> void:
	_active_aoe = null
	_action_timer = 0.35
	state = State.RECOVER
	visual.set_pose("smash_land", facing_dir)


func _start_smash_attack(player: Node2D) -> void:
	_face_player(player)
	state = State.SMASH_WINDUP
	velocity.x = 0.0
	_action_timer = smash_windup
	_smash_target_x = _choose_smash_target_x(player)
	_smash_leap_direction = _choose_smash_leap_direction(player)
	_sync_smash_indicator_radius()
	visual.set_pose("smash_windup", facing_dir)
	SoundManager.play_aoe_cast()


func _tick_smash_windup(delta: float) -> void:
	velocity.x = 0.0
	_action_timer -= delta
	if _action_timer <= 0.0:
		_begin_smash_leap()


func _begin_smash_leap() -> void:
	state = State.SMASH_LEAP
	_smash_min_air_timer = 0.24
	var direction := _smash_leap_direction
	facing_dir = int(direction)
	velocity.x = direction * smash_horizontal_speed
	velocity.y = -smash_jump_velocity
	visual.set_pose("leap", facing_dir)


func _tick_smash_leap(delta: float) -> void:
	_smash_min_air_timer -= delta
	var target_delta := _smash_target_x - global_position.x
	if absf(target_delta) <= 12.0:
		velocity.x = move_toward(velocity.x, 0.0, smash_horizontal_speed * 2.2 * delta)
	else:
		var target_direction := signf(target_delta)
		velocity.x = move_toward(velocity.x, target_direction * smash_horizontal_speed, smash_horizontal_speed * 2.8 * delta)
		facing_dir = int(target_direction)
	if velocity.y >= 0.0:
		_sync_smash_indicator_radius()
		visual.set_pose("smash_fall", facing_dir)
	else:
		visual.set_pose("leap", facing_dir)
	if _smash_min_air_timer <= 0.0 and is_on_floor() and velocity.y >= 0.0:
		_land_smash()


func _land_smash() -> void:
	velocity = Vector2.ZERO
	_apply_smash_damage()
	FeedbackUtil.spawn_text(self, "Smash", Color(1.0, 0.85, 0.28, 1.0), Vector2(0.0, -128.0))
	SoundManager.play_aoe_burst()
	_action_timer = 0.42
	state = State.RECOVER
	visual.set_pose("smash_land", facing_dir)


func _apply_smash_damage() -> void:
	for target in get_tree().get_nodes_in_group("player"):
		if not target is Node2D:
			continue
		if target.has_method("is_alive") and not target.call("is_alive"):
			continue

		var target_center := (target as Node2D).global_position + Vector2(0.0, -22.0)
		var origin := global_position + Vector2(0.0, -16.0)
		if origin.distance_to(target_center) > _current_smash_radius():
			continue

		var direction := (target_center - origin).normalized()
		if direction.length_squared() < 0.01:
			direction = Vector2(float(facing_dir), 0.0)

		var info := DamageInfo.new()
		info.source = self
		info.faction = "enemy"
		info.damage = _phase_damage(stats.attack + 12)
		info.knockback_direction = direction
		info.knockback_force = stats.knockback_force + 90.0
		info.hit_stun_time = stats.hit_stun_time + 0.16
		target.call("receive_hit", info)


func _tick_recover(delta: float) -> void:
	velocity.x = 0.0
	_action_timer -= delta
	if _action_timer <= 0.0:
		_finish_attack()


func _finish_attack() -> void:
	_attack_cooldown_timer = attack_cooldown
	state = State.CHASE
	visual.set_pose("idle", facing_dir)


func _current_bullet_windup() -> float:
	return phase_two_bullet_windup if _phase_two else bullet_windup


func _current_aoe_windup() -> float:
	if _phase_two:
		return maxf(0.2, aoe_windup * phase_two_aoe_windup_multiplier)
	return aoe_windup


func _current_smash_radius() -> float:
	return phase_two_smash_radius if _phase_two else smash_radius


func _choose_smash_target_x(player: Node2D) -> float:
	var left_bound := arena_left + 90.0
	var right_bound := arena_right - 90.0
	if _phase_two:
		var predicted_x := player.global_position.x
		var player_velocity = player.get("velocity")
		if player_velocity is Vector2:
			predicted_x += (player_velocity as Vector2).x * phase_two_smash_prediction_time
		return clampf(predicted_x, left_bound, right_bound)

	var escape_direction := -1.0 if player.global_position.x > global_position.x else 1.0
	if _phase_one_escape_points_into_edge(escape_direction, left_bound, right_bound):
		var cross_direction := -escape_direction
		var cross_target := player.global_position.x + cross_direction * phase_one_smash_escape_distance
		return clampf(cross_target, left_bound, right_bound)
	var escape_target := global_position.x + escape_direction * phase_one_smash_escape_distance
	return clampf(escape_target, left_bound, right_bound)


func _choose_smash_leap_direction(player: Node2D) -> float:
	if _phase_two:
		return -1.0 if _smash_target_x < global_position.x else 1.0
	return -1.0 if _smash_target_x < global_position.x else 1.0


func _phase_one_escape_points_into_edge(escape_direction: float, left_bound: float, right_bound: float) -> bool:
	if escape_direction < 0.0 and global_position.x <= left_bound + phase_one_smash_edge_buffer:
		return true
	if escape_direction > 0.0 and global_position.x >= right_bound - phase_one_smash_edge_buffer:
		return true
	return false


func _sync_smash_indicator_radius() -> void:
	if visual.has_method("set_smash_indicator_radius"):
		visual.call("set_smash_indicator_radius", _current_smash_radius())


func _phase_damage(base_damage: int) -> int:
	if not _phase_two:
		return base_damage
	return int(round(float(base_damage) * phase_two_damage_multiplier))


func _enter_phase_two() -> void:
	if _phase_two or state == State.DEAD:
		return
	_phase_two = true
	if visual.has_method("set_enraged"):
		visual.call("set_enraged", true)
	_sync_smash_indicator_radius()
	FeedbackUtil.spawn_text(self, "Enraged", Color(1.0, 0.28, 0.18, 1.0), Vector2(0.0, -138.0))
	SoundManager.play_aoe_cast()


func _face_player(player: Node2D) -> void:
	var delta_x := player.global_position.x - global_position.x
	if absf(delta_x) > 3.0:
		facing_dir = -1 if delta_x < 0.0 else 1


func _player_is_in_arena(player: Node2D) -> bool:
	return player.global_position.y >= activation_y or player.global_position.x >= activation_x


func _get_player():
	var player = get_tree().get_first_node_in_group("player")
	if player is Node2D and player.has_method("is_alive") and player.call("is_alive"):
		return player
	return null


func _on_hp_changed(current: int, maximum: int) -> void:
	if health_bar == null:
		return
	health_bar.max_value = maximum
	health_bar.value = current
	health_bar.visible = current > 0
	if current > 0 and current <= int(maximum * 0.5):
		_enter_phase_two()


func _die() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	velocity = Vector2.ZERO
	if _active_aoe != null and is_instance_valid(_active_aoe):
		_active_aoe.queue_free()
		_active_aoe = null
	collision_shape.set_deferred("disabled", true)
	hurtbox.set_deferred("monitorable", false)
	hurtbox.set_deferred("monitoring", false)
	health_bar.hide()
	visual.set_pose("dead", facing_dir)
	FeedbackUtil.spawn_text(self, "Boss Down", Color(0.85, 0.95, 0.78, 1.0), Vector2(0.0, -122.0))
	SoundManager.play_enemy_down()
	died.emit(self)
	set_physics_process(false)
