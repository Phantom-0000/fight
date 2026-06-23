class_name BossMole
extends CharacterBody2D

signal died(enemy)

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")
const DamageInfo := preload("res://scripts/combat/damage_info.gd")
const BOSS_BULLET_SCENE := preload("res://scenes/attacks/BossBullet.tscn")
const MOLE_SPIKE_SCENE := preload("res://scenes/attacks/MoleSpike.tscn")

enum State {
	IDLE,
	CHASE,
	BURROW_WINDUP,
	BURROW_DASH,
	SPIKE_CAST,
	TAIL_SHOOT,
	TAIL_SWEEP_WINDUP,
	TAIL_SWEEP,
	RECOVER,
	DEAD,
}

@export var max_hp: int = 600
@export var soul_reward: int = 4500
@export var attack: int = 21
@export var defense: int = 6
@export var walk_speed: float = 110.0
@export var attack_cooldown: float = 0.8
@export var gravity: float = 980.0
@export var activation_y: float = 600.0
@export var activation_x: float = 400.0
@export var arena_left: float = 80.0
@export var arena_right: float = 1240.0

@onready var stats: CombatStats = $Stats
@onready var visual: Node2D = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var dash_hitbox: Hitbox = $DashHitbox
@onready var sweep_hitbox: Hitbox = $SweepHitbox
@onready var health_bar: ProgressBar = $HealthBar
@onready var dash_indicator: ColorRect = $DashIndicator

var state := State.IDLE
var facing_dir: int = -1
var _attack_cooldown_timer: float = 1.0
var _action_timer: float = 0.0
var _bullet_shots_remaining: int = 0
var _attack_index: int = 0
var _last_attack: int = -1
var _phase_two: bool = false
var _activated: bool = false
var _dash_target_x: float = 0.0
var _dash_start_x: float = 0.0
var _spawned_attacks: Array[Node] = []

func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	floor_snap_length = 8.0
	stats.configure(max_hp, 0, attack, defense, walk_speed, 0.0, attack_cooldown, 0.12, 330.0)
	stats.died.connect(_die)
	stats.hp_changed.connect(_on_hp_changed)
	hurtbox.faction = "enemy"
	dash_hitbox.faction = "enemy"
	sweep_hitbox.faction = "enemy"
	dash_indicator.hide()
	visual.set_pose("idle", facing_dir)
	_on_hp_changed(stats.hp, stats.max_hp)

func _physics_process(delta: float) -> void:
	_attack_cooldown_timer = max(0.0, _attack_cooldown_timer - delta)

	if not is_on_floor() and state != State.BURROW_DASH and state != State.BURROW_WINDUP:
		velocity.y += gravity * delta
	elif velocity.y > 0.0 and state != State.BURROW_DASH and state != State.BURROW_WINDUP:
		velocity.y = 0.0

	match state:
		State.DEAD:
			velocity = Vector2.ZERO
		State.BURROW_WINDUP:
			_tick_burrow_windup(delta)
		State.BURROW_DASH:
			_tick_burrow_dash(delta)
		State.SPIKE_CAST:
			_tick_spike_cast(delta)
		State.TAIL_SHOOT:
			_tick_tail_shoot(delta)
		State.TAIL_SWEEP_WINDUP:
			_tick_tail_sweep_windup(delta)
		State.TAIL_SWEEP:
			_tick_tail_sweep(delta)
		State.RECOVER:
			_tick_recover(delta)
		_:
			_tick_idle_or_chase()

	if state != State.BURROW_DASH and state != State.BURROW_WINDUP:
		move_and_slide()
		global_position.x = clampf(global_position.x, arena_left, arena_right)

func receive_hit(raw_info: Variant) -> void:
	var info := DamageInfo.from_variant(raw_info)
	var damage_info := info.to_dictionary()
	if state == State.DEAD or state == State.BURROW_DASH or state == State.BURROW_WINDUP:
		return
	var actual_damage := stats.take_damage(int(damage_info.get("damage", 0)))
	if actual_damage > 0:
		FeedbackUtil.spawn_text(self, "%d" % actual_damage, Color(1.0, 0.12, 0.08, 1.0), Vector2(0.0, -80.0))
		if visual.has_method("flash_hit"):
			visual.call("flash_hit")
		SoundManager.play_hit()

func _tick_idle_or_chase() -> void:
	var player = _get_player()
	if player == null:
		state = State.IDLE
		velocity.x = 0.0
		visual.set_pose("idle", facing_dir)
		return
	if not _activated:
		if not _player_is_in_arena(player):
			state = State.IDLE
			velocity.x = 0.0
			visual.set_pose("idle", facing_dir)
			return
		_activated = true

	_face_player(player)
	if _attack_cooldown_timer <= 0.0:
		_start_next_attack(player)
		return

	var distance_x := absf(player.global_position.x - global_position.x)
	if distance_x > 220.0:
		state = State.CHASE
		velocity.x = float(facing_dir) * walk_speed
	else:
		state = State.IDLE
		velocity.x = 0.0
	visual.set_pose("walk" if absf(velocity.x) > 1.0 else "idle", facing_dir)

func _start_next_attack(player: Node2D) -> void:
	var distance_x := absf(player.global_position.x - global_position.x)
	if distance_x < 140.0 and _last_attack != 3:
		_last_attack = 3
		_start_tail_sweep()
		return
	
	var attack_kind := _attack_index % 3
	_attack_index += 1
	if attack_kind == 2 and distance_x < 140.0:
		attack_kind = _attack_index % 3
		_attack_index += 1
		
	_last_attack = attack_kind
	match attack_kind:
		0: _start_burrow_dash(player)
		1: _start_spike_cast(player)
		2: _start_tail_shoot(player)

func _start_burrow_dash(player: Node2D) -> void:
	state = State.BURROW_WINDUP
	velocity = Vector2.ZERO
	_action_timer = 0.8 if _phase_two else 1.0
	_dash_start_x = global_position.x
	
	var dash_dir := 1.0 if player.global_position.x > global_position.x else -1.0
	var distance_to_player := absf(player.global_position.x - global_position.x)
	var dash_distance := minf(distance_to_player + 200.0, 600.0) # dash up to 200px past player, max 600px
	_dash_target_x = clampf(global_position.x + dash_distance * dash_dir, arena_left, arena_right)
	
	facing_dir = 1 if _dash_target_x > global_position.x else -1
	visual.set_pose("burrow_windup", facing_dir)
	SoundManager.play_enemy_attack()
	if visual.has_method("set_burrowed"):
		visual.call("set_burrowed", true)
	hurtbox.set_deferred("monitorable", false)
	collision_shape.set_deferred("disabled", true)
	
	dash_indicator.size.x = absf(_dash_target_x - _dash_start_x)
	dash_indicator.size.y = 8.0
	dash_indicator.position = Vector2(minf(_dash_start_x, _dash_target_x) - global_position.x, 20.0)
	dash_indicator.show()

func _tick_burrow_windup(delta: float) -> void:
	_action_timer -= delta
	if _action_timer <= 0.0:
		state = State.BURROW_DASH
		_action_timer = 0.3 if _phase_two else 0.4
		dash_hitbox.activate(self, facing_dir, _phase_damage(stats.attack + 12), stats.knockback_force + 150.0, _action_timer, stats.hit_stun_time + 0.1)
		dash_hitbox.position = Vector2(0, -24)
		dash_indicator.hide()
		SoundManager.play_aoe_cast()

func _tick_burrow_dash(delta: float) -> void:
	_action_timer -= delta
	var progress = 1.0 - max(0.0, _action_timer / (0.3 if _phase_two else 0.4))
	global_position.x = lerpf(_dash_start_x, _dash_target_x, progress)
	if _action_timer <= 0.0:
		global_position.x = _dash_target_x
		dash_hitbox.deactivate()
		hurtbox.set_deferred("monitorable", true)
		collision_shape.set_deferred("disabled", false)
		if visual.has_method("set_burrowed"):
			visual.call("set_burrowed", false)
		_action_timer = 0.4
		state = State.RECOVER
		visual.set_pose("idle", facing_dir)


func _start_spike_cast(player: Node2D) -> void:
	_face_player(player)
	state = State.SPIKE_CAST
	velocity.x = 0.0
	_action_timer = 0.4 # Fast cast time, boss can move quickly after
	visual.set_pose("spike_cast", facing_dir)
	SoundManager.play_aoe_cast()
	
	var num_spikes = 5 if _phase_two else 3
	var base_x = player.global_position.x
	var player_vx = player.get("velocity").x if player.get("velocity") != null else 0.0
	
	var parent := get_tree().current_scene
	if parent == null: parent = get_parent()
	for i in range(num_spikes):
		var spike = MOLE_SPIKE_SCENE.instantiate() as Node2D
		parent.add_child(spike)
		_track_spawned_attack(spike)
		var offset = (i - num_spikes/2) * 120.0
		var predicted_x = clampf(base_x + offset + player_vx * 0.4, arena_left, arena_right)
		spike.global_position = Vector2(predicted_x, global_position.y)
		var windup = 0.9 + (i * 0.1)
		spike.call("setup", self, _phase_damage(stats.attack + 6), stats.knockback_force + 80.0, stats.hit_stun_time + 0.05, windup)

func _tick_spike_cast(delta: float) -> void:
	_action_timer -= delta
	if _action_timer <= 0.0:
		_finish_attack()

func _start_tail_shoot(player: Node2D) -> void:
	_face_player(player)
	state = State.TAIL_SHOOT
	velocity.x = 0.0
	_bullet_shots_remaining = 4 if _phase_two else 3
	_action_timer = 0.3
	visual.set_pose("shoot", facing_dir)

func _tick_tail_shoot(delta: float) -> void:
	_action_timer -= delta
	if _action_timer <= 0.0:
		if _bullet_shots_remaining > 0:
			_fire_bullet()
			_bullet_shots_remaining -= 1
			_action_timer = 0.2
			visual.set_pose("shoot", facing_dir)
		else:
			_finish_attack()

func _fire_bullet() -> void:
	var player = _get_player()
	if player != null: _face_player(player)
	var origin := global_position + Vector2(25.0 * facing_dir, -38.0)
	var target := origin + Vector2(240.0 * facing_dir, 0.0)
	if player != null: target = player.global_position + Vector2(0.0, -20.0)
	var direction := (target - origin).normalized()
	var parent := get_tree().current_scene
	if parent == null: parent = get_parent()
	var bullet = BOSS_BULLET_SCENE.instantiate() as Area2D
	parent.add_child(bullet)
	_track_spawned_attack(bullet)
	var speed = 300.0 if _phase_two else 240.0
	bullet.call("setup", self, origin, direction, stats.attack, speed, stats.knockback_force, stats.hit_stun_time, 10.0, Color(0.6, 0.4, 0.2, 0.9), Color(0.8, 0.6, 0.4, 0.9), Color(0.5, 0.3, 0.2, 0.5))
	SoundManager.play_enemy_attack()

func _start_tail_sweep() -> void:
	state = State.TAIL_SWEEP_WINDUP
	velocity.x = 0.0
	_action_timer = 0.8
	visual.set_pose("sweep_windup", facing_dir)
	SoundManager.play_aoe_cast()

func _tick_tail_sweep_windup(delta: float) -> void:
	_action_timer -= delta
	if _action_timer <= 0.0:
		state = State.TAIL_SWEEP
		_action_timer = 0.2
		var s_scale = 1.3 if _phase_two else 1.0
		sweep_hitbox.scale = Vector2(s_scale, s_scale)
		sweep_hitbox.position = Vector2(62.0 * facing_dir, -38.0)
		sweep_hitbox.activate(self, facing_dir, _phase_damage(stats.attack + 15), stats.knockback_force + 200.0, 0.2, stats.hit_stun_time + 0.1)
		visual.set_pose("sweep_active", facing_dir)
		SoundManager.play_attack()

func _tick_tail_sweep(delta: float) -> void:
	_action_timer -= delta
	if _action_timer <= 0.0:
		_action_timer = 0.3
		state = State.RECOVER
		visual.set_pose("idle", facing_dir)

func _tick_recover(delta: float) -> void:
	_action_timer -= delta
	if _action_timer <= 0.0:

		_finish_attack()

func _finish_attack() -> void:
	_attack_cooldown_timer = attack_cooldown
	state = State.CHASE
	visual.set_pose("idle", facing_dir)


func _phase_damage(base_damage: int) -> int:
	return int(round(float(base_damage) * 1.2)) if _phase_two else base_damage

func _enter_phase_two() -> void:
	if _phase_two or state == State.DEAD: return
	_phase_two = true
	if visual.has_method("set_enraged"):
		visual.call("set_enraged", true)
	FeedbackUtil.spawn_text(self, "Enraged", Color(1.0, 0.28, 0.18, 1.0), Vector2(0.0, -100.0))
	SoundManager.play_aoe_cast()

func _face_player(player: Node2D) -> void:
	var delta_x := player.global_position.x - global_position.x
	if absf(delta_x) > 3.0:
		facing_dir = -1 if delta_x < 0.0 else 1

func _player_is_in_arena(player: Node2D) -> bool:
	return player.global_position.y >= activation_y or absf(player.global_position.x - global_position.x) <= 600.0

func _get_player():
	var player = get_tree().get_first_node_in_group("player")
	if player is Node2D and player.has_method("is_alive") and player.call("is_alive"):
		return player
	return null

func _track_spawned_attack(attack_node: Node) -> void:
	if attack_node == null:
		return
	_spawned_attacks.append(attack_node)

func _clear_spawned_attacks() -> void:
	for attack_node in _spawned_attacks:
		if is_instance_valid(attack_node):
			attack_node.queue_free()
	_spawned_attacks.clear()

func _on_hp_changed(current: int, maximum: int) -> void:
	if health_bar != null:
		health_bar.max_value = maximum
		health_bar.value = current
		health_bar.visible = current > 0
	if current > 0 and current <= int(maximum * 0.5):
		_enter_phase_two()

func _die() -> void:
	if state == State.DEAD: return
	state = State.DEAD
	velocity = Vector2.ZERO
	dash_hitbox.deactivate()
	sweep_hitbox.deactivate()
	_clear_spawned_attacks()
	collision_shape.set_deferred("disabled", true)
	hurtbox.set_deferred("monitorable", false)
	hurtbox.set_deferred("monitoring", false)
	health_bar.hide()
	dash_indicator.hide()
	if visual.has_method("set_burrowed"):
		visual.call("set_burrowed", false)
	visual.set_pose("dead", facing_dir)
	FeedbackUtil.spawn_text(self, "Boss Down", Color(0.85, 0.95, 0.78, 1.0), Vector2(0.0, -122.0))
	SoundManager.play_enemy_down()
	died.emit(self)
	set_physics_process(false)
