class_name Player
extends CharacterBody2D

signal died

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")

enum State {
	IDLE,
	RUN,
	JUMP,
	FALL,
	ATTACK,
	DODGE,
	HURT,
	DEAD,
}

@export var gravity: float = 980.0
@export var skill_mp_cost: int = 10
@export var skill_bonus_damage: int = 10
@export var dodge_speed: float = 620.0
@export var dodge_duration: float = 0.18
@export var dodge_cooldown: float = 0.32

@onready var stats: CombatStats = $Stats
@onready var visual: ActorVisual = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var attack_hitbox: Hitbox = $AttackHitbox
@onready var skill_hitbox: Hitbox = $SkillHitbox

var state := State.IDLE
var facing_dir: int = 1
var _attack_timer: float = 0.0
var _hurt_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _dodge_direction: int = 1
var _invincible_timer: float = 0.0
var _dodge_collision_exceptions: Array[PhysicsBody2D] = []


func _ready() -> void:
	add_to_group("player")
	_ensure_input_actions()
	floor_snap_length = 6.0
	hurtbox.faction = "player"
	attack_hitbox.faction = "player"
	skill_hitbox.faction = "player"
	stats.died.connect(_die)
	PlayerProgress.apply_to(stats)
	visual.set_pose("idle", facing_dir)


func _physics_process(delta: float) -> void:
	if state != State.DEAD:
		stats.regen_mp(delta)
	_attack_cooldown_timer = max(0.0, _attack_cooldown_timer - delta)
	_dodge_cooldown_timer = max(0.0, _dodge_cooldown_timer - delta)
	_invincible_timer = max(0.0, _invincible_timer - delta)
	_update_invincibility_visual()

	if Input.is_action_just_pressed("dodge") and _can_start_dodge():
		_start_dodge()

	if not is_on_floor():
		velocity.y += gravity * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

	match state:
		State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, stats.move_speed * delta)
		State.HURT:
			_tick_hurt(delta)
		State.DODGE:
			_tick_dodge(delta)
		State.ATTACK:
			_tick_attack(delta)
		_:
			_read_movement_input()

	move_and_slide()

	if state != State.ATTACK and state != State.DODGE and state != State.HURT and state != State.DEAD:
		_update_locomotion_pose()


func receive_hit(damage_info: Dictionary) -> void:
	var ignore_invincible := bool(damage_info.get("ignore_invincible", false))
	if state == State.DEAD or state == State.DODGE or (_invincible_timer > 0.0 and not ignore_invincible):
		return

	var raw_damage := int(damage_info.get("damage", 0))
	var actual_damage := stats.take_damage(raw_damage)
	if actual_damage > 0:
		FeedbackUtil.spawn_text(self, "-%d" % actual_damage, Color(1.0, 0.12, 0.08, 1.0), Vector2(0.0, -76.0))
		SoundManager.play_player_hurt()
	if stats.hp <= 0:
		return

	var knockback_direction: Vector2 = damage_info.get("knockback_direction", Vector2(float(-facing_dir), 0.0))
	var force := float(damage_info.get("knockback_force", stats.knockback_force))
	velocity.x = knockback_direction.x * force
	velocity.y = -130.0
	_hurt_timer = float(damage_info.get("hit_stun_time", stats.hit_stun_time))
	_invincible_timer = 0.5
	state = State.HURT
	attack_hitbox.deactivate()
	skill_hitbox.deactivate()
	visual.flash_hit()
	visual.set_pose("hurt", facing_dir)


func revive(spawn_position: Vector2) -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	state = State.IDLE
	_attack_timer = 0.0
	_hurt_timer = 0.0
	_attack_cooldown_timer = 0.0
	_dodge_timer = 0.0
	_dodge_cooldown_timer = 0.0
	_invincible_timer = 0.3
	_clear_dodge_collision_exceptions()
	stats.reset()
	collision_shape.set_deferred("disabled", false)
	hurtbox.set_deferred("monitorable", true)
	hurtbox.set_deferred("monitoring", true)
	visual.modulate = Color.WHITE
	visual.set_pose("idle", facing_dir)


func is_alive() -> bool:
	return state != State.DEAD


func _read_movement_input() -> void:
	var axis := Input.get_axis("move_left", "move_right")
	velocity.x = axis * stats.move_speed
	if abs(axis) > 0.01:
		facing_dir = -1 if axis < 0.0 else 1

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = -stats.jump_velocity

	if Input.is_action_just_pressed("dodge") and _can_start_dodge():
		_start_dodge()
		return

	if Input.is_action_just_pressed("skill"):
		if _start_attack(true):
			return
	if Input.is_action_just_pressed("attack"):
		_start_attack(false)


func _can_start_dodge() -> bool:
	return state != State.DEAD and state != State.HURT and state != State.DODGE and _dodge_cooldown_timer <= 0.0


func _start_dodge() -> void:
	var axis := Input.get_axis("move_left", "move_right")
	if abs(axis) > 0.01:
		_dodge_direction = -1 if axis < 0.0 else 1
	else:
		_dodge_direction = facing_dir

	facing_dir = _dodge_direction
	state = State.DODGE
	_dodge_timer = dodge_duration
	_dodge_cooldown_timer = dodge_cooldown
	_invincible_timer = max(_invincible_timer, dodge_duration + 0.06)
	velocity.x = float(_dodge_direction) * dodge_speed
	attack_hitbox.deactivate()
	skill_hitbox.deactivate()
	hurtbox.set_deferred("monitorable", false)
	hurtbox.set_deferred("monitoring", false)
	_add_dodge_collision_exceptions()
	visual.modulate = Color(1.0, 1.0, 1.0, 0.72)
	visual.set_pose("dodge", facing_dir)
	SoundManager.play_dodge()


func _tick_dodge(delta: float) -> void:
	_dodge_timer -= delta
	velocity.x = float(_dodge_direction) * dodge_speed
	if _dodge_timer <= 0.0:
		_finish_dodge()


func _finish_dodge() -> void:
	_clear_dodge_collision_exceptions()
	if state == State.DEAD:
		return
	hurtbox.set_deferred("monitorable", true)
	hurtbox.set_deferred("monitoring", true)
	visual.modulate = Color.WHITE
	if state == State.DODGE:
		state = State.IDLE


func _update_invincibility_visual() -> void:
	if state == State.DEAD:
		visual.modulate = Color.WHITE
		return
	if state == State.DODGE:
		return
	if _invincible_timer <= 0.0:
		visual.modulate = Color.WHITE
		return

	var blink_phase := int(Time.get_ticks_msec() / 70) % 2
	if blink_phase == 0:
		visual.modulate = Color(1.0, 1.0, 1.0, 0.45)
	else:
		visual.modulate = Color(0.72, 0.92, 1.0, 0.9)


func _start_attack(use_skill: bool) -> bool:
	if _attack_cooldown_timer > 0.0:
		return false
	if use_skill and not stats.spend_mp(skill_mp_cost):
		return false

	state = State.ATTACK
	_attack_timer = 0.24
	_attack_cooldown_timer = max(stats.attack_cooldown, 0.26)
	if use_skill:
		_attack_timer = 0.34
		_attack_cooldown_timer = max(stats.attack_cooldown, 0.48)
	velocity.x *= 0.25

	var active_hitbox := attack_hitbox
	var offset_x := 30.0
	var damage := stats.attack
	var force := stats.knockback_force
	var duration := 0.12
	var stun := stats.hit_stun_time
	if use_skill:
		active_hitbox = skill_hitbox
		offset_x = 46.0
		damage += skill_bonus_damage
		force += 80.0
		duration = 0.18
		stun += 0.08
	active_hitbox.position = Vector2(offset_x * facing_dir, -27.0)
	active_hitbox.activate(self, facing_dir, damage, force, duration, stun)
	if use_skill:
		SoundManager.play_skill()
	else:
		SoundManager.play_attack()
	visual.set_pose("skill" if use_skill else "attack", facing_dir)
	return true


func _tick_attack(delta: float) -> void:
	_attack_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, stats.move_speed * 5.0 * delta)
	if _attack_timer <= 0.0:
		state = State.IDLE
		_update_locomotion_pose()


func _tick_hurt(delta: float) -> void:
	_hurt_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, stats.move_speed * 2.0 * delta)
	if _hurt_timer <= 0.0:
		state = State.IDLE
		_update_locomotion_pose()


func _update_locomotion_pose() -> void:
	if not is_on_floor():
		state = State.JUMP if velocity.y < 0.0 else State.FALL
	elif abs(velocity.x) > 5.0:
		state = State.RUN
	else:
		state = State.IDLE

	var pose_name := "idle"
	match state:
		State.RUN:
			pose_name = "run"
		State.JUMP:
			pose_name = "jump"
		State.FALL:
			pose_name = "fall"
		_:
			pose_name = "idle"
	visual.set_pose(pose_name, facing_dir)


func _die() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	_clear_dodge_collision_exceptions()
	attack_hitbox.deactivate()
	skill_hitbox.deactivate()
	collision_shape.set_deferred("disabled", true)
	hurtbox.set_deferred("monitorable", false)
	hurtbox.set_deferred("monitoring", false)
	visual.modulate = Color.WHITE
	visual.set_pose("dead", facing_dir)
	FeedbackUtil.spawn_text(self, "Down", Color(1.0, 0.35, 0.28, 1.0), Vector2(0.0, -74.0))
	SoundManager.play_player_hurt()
	died.emit()


func _add_dodge_collision_exceptions() -> void:
	_clear_dodge_collision_exceptions()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is PhysicsBody2D:
			continue
		var enemy_body := enemy as PhysicsBody2D
		add_collision_exception_with(enemy_body)
		enemy_body.add_collision_exception_with(self)
		_dodge_collision_exceptions.append(enemy_body)


func _clear_dodge_collision_exceptions() -> void:
	for enemy_body in _dodge_collision_exceptions:
		if is_instance_valid(enemy_body):
			remove_collision_exception_with(enemy_body)
			enemy_body.remove_collision_exception_with(self)
	_dodge_collision_exceptions.clear()


func _ensure_input_actions() -> void:
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_left", KEY_LEFT)
	_add_key_action("move_right", KEY_D)
	_add_key_action("move_right", KEY_RIGHT)
	_add_key_action("jump", KEY_SPACE)
	_add_key_action("attack", KEY_J)
	_add_key_action("skill", KEY_K)
	_add_key_action("dodge", KEY_L)


func _add_key_action(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	for event in InputMap.action_get_events(action_name):
		if event is InputEventKey and (event.keycode == keycode or event.physical_keycode == keycode):
			return

	var key_event := InputEventKey.new()
	key_event.keycode = keycode
	key_event.physical_keycode = keycode
	InputMap.action_add_event(action_name, key_event)
