class_name Player
extends CharacterBody2D

signal died

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")
const DamageInfo := preload("res://scripts/combat/damage_info.gd")
const PLAYER_PROJECTILE_SCENE := preload("res://scenes/attacks/PlayerProjectile.tscn")
const GREATSWORD_HITBOX_BASE_POINTS := [
	Vector2(0.0, -72.0),
	Vector2(39.0, -66.0),
	Vector2(74.0, -48.0),
	Vector2(101.0, -22.0),
	Vector2(112.0, 0.0),
	Vector2(101.0, 22.0),
	Vector2(74.0, 48.0),
	Vector2(39.0, 66.0),
	Vector2(0.0, 72.0),
]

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
@export var skill_bonus_damage: int = 10
@export var magic_bolt_mp_cost: int = 10
@export var toad_burst_mp_cost: int = 20
@export var greatsword_charge_mp_cost: int = 10
@export var magic_bolt_speed: float = 470.0
@export var dodge_sp_cost: int = 10
@export var dodge_speed: float = 620.0
@export var dodge_duration: float = 0.18
@export var dodge_cooldown: float = 0.32

@onready var stats: CombatStats = $Stats
@onready var visual: ActorVisual = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var attack_hitbox: Hitbox = $AttackHitbox
@onready var skill_hitbox: Hitbox = $SkillHitbox
@onready var greatsword_hitbox: Hitbox = $GreatswordHitbox

var state := State.IDLE
var facing_dir: int = 1
var _attack_timer: float = 0.0
var _hurt_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _attack_recovery_cooldown: float = 0.0
var _attack_is_skill: bool = false
var _attack_hit_delay: float = 0.0
var _attack_hit_triggered: bool = false
var _pending_attack_position: Vector2 = Vector2.ZERO
var _pending_attack_damage: int = 0
var _pending_attack_force: float = 0.0
var _pending_attack_duration: float = 0.0
var _pending_attack_stun: float = 0.0
var _pending_attack_scale: Vector2 = Vector2.ONE
var _pending_attack_release_pose: StringName = &""
var _pending_hitbox: Hitbox = null
var _attack_style_id: String = ""
var _combo_limit: int = 3
var _is_greatsword_charge: bool = false
var _combo_step: int = 0
var _combo_buffered: bool = false
var _combo_reset_timer: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _dodge_direction: int = 1
var _invincible_timer: float = 0.0
var _dodge_collision_exceptions: Array[PhysicsBody2D] = []
var _air_jump_used: bool = false
var _last_safe_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("player")
	_ensure_input_actions()
	floor_snap_length = 6.0
	hurtbox.faction = "player"
	attack_hitbox.faction = "player"
	skill_hitbox.faction = "player"
	greatsword_hitbox.faction = "player"
	stats.died.connect(_die)
	PlayerProgress.apply_to(stats)
	stats.hp_changed.connect(_on_hp_changed_for_progress)
	stats.mp_changed.connect(_on_mp_changed_for_progress)
	stats.sp_changed.connect(_on_sp_changed_for_progress)
	PlayerProgress.capture_stats(stats)
	call_deferred("_reset_safe_position")
	visual.set_pose("idle", facing_dir)


func _physics_process(delta: float) -> void:
	if state != State.DEAD:
		stats.regen_mp(delta)
		stats.regen_sp(delta)
	_attack_cooldown_timer = max(0.0, _attack_cooldown_timer - delta)
	if state != State.ATTACK:
		_combo_reset_timer = max(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer <= 0.0:
			_combo_step = 0
			_combo_buffered = false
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
	if is_on_floor():
		_air_jump_used = false
		if state != State.DEAD:
			_last_safe_position = global_position

	if state != State.ATTACK and state != State.DODGE and state != State.HURT and state != State.DEAD:
		_update_locomotion_pose()


func receive_hit(raw_info: Variant) -> void:
	var info := DamageInfo.from_variant(raw_info)
	var damage_info := info.to_dictionary()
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

	if _is_greatsword_charge and state == State.ATTACK:
		_invincible_timer = 0.28
		visual.flash_hit()
		return

	var knockback_direction: Vector2 = damage_info.get("knockback_direction", Vector2(float(-facing_dir), 0.0))
	var force := float(damage_info.get("knockback_force", stats.knockback_force))
	velocity.x = knockback_direction.x * force
	velocity.y = -130.0
	_hurt_timer = float(damage_info.get("hit_stun_time", stats.hit_stun_time))
	_invincible_timer = 0.5
	state = State.HURT
	_attack_is_skill = false
	_is_greatsword_charge = false
	_combo_buffered = false
	_clear_pending_basic_attack()
	_deactivate_attack_hitboxes()
	visual.flash_hit()
	visual.set_pose("hurt", facing_dir)


func revive(spawn_position: Vector2) -> void:
	global_position = spawn_position
	_last_safe_position = spawn_position
	velocity = Vector2.ZERO
	state = State.IDLE
	_attack_timer = 0.0
	_hurt_timer = 0.0
	_attack_cooldown_timer = 0.0
	_attack_recovery_cooldown = 0.0
	_attack_is_skill = false
	_is_greatsword_charge = false
	_clear_pending_basic_attack()
	_deactivate_attack_hitboxes()
	_combo_step = 0
	_combo_buffered = false
	_combo_reset_timer = 0.0
	_dodge_timer = 0.0
	_dodge_cooldown_timer = 0.0
	_air_jump_used = false
	_invincible_timer = 0.3
	_clear_dodge_collision_exceptions()
	PlayerProgress.restore_vitals_to(stats)
	collision_shape.set_deferred("disabled", false)
	hurtbox.set_deferred("monitorable", true)
	hurtbox.set_deferred("monitoring", true)
	visual.modulate = Color.WHITE
	visual.set_pose("idle", facing_dir)


func is_alive() -> bool:
	return state != State.DEAD


func get_soul_drop_position() -> Vector2:
	if state == State.DEAD:
		return global_position
	if _last_safe_position != Vector2.ZERO:
		return _last_safe_position
	return global_position


func _reset_safe_position() -> void:
	_last_safe_position = global_position


func _on_hp_changed_for_progress(_current: int, _maximum: int) -> void:
	PlayerProgress.capture_stats(stats)


func _on_mp_changed_for_progress(_current: int, _maximum: int) -> void:
	PlayerProgress.capture_stats(stats)


func _on_sp_changed_for_progress(_current: int, _maximum: int) -> void:
	PlayerProgress.capture_stats(stats)


func _read_movement_input() -> void:
	var axis := Input.get_axis("move_left", "move_right")
	velocity.x = axis * stats.move_speed
	if abs(axis) > 0.01:
		facing_dir = -1 if axis < 0.0 else 1

	if Input.is_action_just_pressed("jump"):
		_try_jump()

	if Input.is_action_just_pressed("dodge") and _can_start_dodge():
		_start_dodge()
		return

	if Input.is_action_just_pressed("skill"):
		if _start_attack(true):
			return
	if Input.is_action_just_pressed("attack"):
		_start_attack(false)


func _can_start_dodge() -> bool:
	return (
		state != State.DEAD
		and state != State.HURT
		and state != State.DODGE
		and not _is_greatsword_charge
		and _dodge_cooldown_timer <= 0.0
		and stats.sp >= dodge_sp_cost
	)


func _try_jump() -> void:
	if is_on_floor():
		velocity.y = -stats.jump_velocity
		_air_jump_used = false
		return
	if not PlayerProgress.has_ability(PlayerProgress.ABILITY_DOUBLE_JUMP):
		return
	if _air_jump_used:
		return
	velocity.y = -stats.jump_velocity * (2.0 / 3.0)
	_air_jump_used = true
	visual.set_pose("jump", facing_dir)


func _start_dodge() -> void:
	if not stats.spend_sp(dodge_sp_cost):
		return
	var axis := Input.get_axis("move_left", "move_right")
	if abs(axis) > 0.01:
		_dodge_direction = -1 if axis < 0.0 else 1
	else:
		_dodge_direction = facing_dir

	facing_dir = _dodge_direction
	state = State.DODGE
	_clear_pending_basic_attack()
	_is_greatsword_charge = false
	_dodge_timer = dodge_duration
	_dodge_cooldown_timer = dodge_cooldown
	stats.delay_sp_recovery(dodge_duration + stats.sp_recovery_delay)
	_invincible_timer = max(_invincible_timer, dodge_duration + 0.06)
	velocity.x = float(_dodge_direction) * dodge_speed
	_deactivate_attack_hitboxes()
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
	var selected_style := PlayerProgress.get_selected_style_id()
	if use_skill:
		if selected_style == PlayerProgress.STYLE_GREATSWORD:
			if PlayerProgress.get_selected_skill_id() == PlayerProgress.SKILL_TOAD_BURST and PlayerProgress.has_skill(PlayerProgress.SKILL_TOAD_BURST):
				return _start_toad_burst(PlayerProgress.STYLE_GREATSWORD)
			return _start_greatsword_charge()
		return _start_selected_skill()
	if selected_style == PlayerProgress.STYLE_GREATSWORD:
		return _start_greatsword_attack(1)
	return _start_basic_attack(1)


func _start_basic_attack(step: int) -> bool:
	state = State.ATTACK
	_attack_is_skill = false
	_is_greatsword_charge = false
	_attack_style_id = PlayerProgress.STYLE_SHORT_SWORD
	_combo_limit = 3
	_combo_step = clampi(step, 1, 3)
	_combo_buffered = false
	_combo_reset_timer = 0.78

	var attack_durations := [0.32, 0.36, 0.52]
	var hit_delays := [0.10, 0.12, 0.22]
	var active_durations := [0.08, 0.09, 0.12]
	var damage_bonus := [0, 3, 9]
	var force_bonus := [0.0, 35.0, 95.0]
	var offsets := [28.0, 32.0, 39.0]
	var cooldowns := [0.08, 0.1, 0.22]
	var index := _combo_step - 1

	_attack_timer = float(attack_durations[index])
	_attack_recovery_cooldown = float(cooldowns[index])
	_attack_cooldown_timer = 0.0
	velocity.x *= 0.45 if _combo_step < 3 else 0.16
	_deactivate_attack_hitboxes()
	_attack_hit_delay = float(hit_delays[index])
	_attack_hit_triggered = false
	_pending_hitbox = attack_hitbox
	_pending_attack_position = Vector2(float(offsets[index]) * facing_dir, -27.0)
	_pending_attack_damage = PlayerProgress.get_short_sword_attack(15) + int(damage_bonus[index])
	_pending_attack_force = stats.knockback_force + float(force_bonus[index])
	_pending_attack_duration = float(active_durations[index])
	_pending_attack_stun = stats.hit_stun_time + (0.04 if _combo_step == 3 else 0.0)
	_pending_attack_scale = Vector2.ONE
	_pending_attack_release_pose = &""
	SoundManager.play_attack()
	visual.set_pose("attack_%d" % _combo_step, facing_dir)
	return true


func _start_greatsword_attack(step: int) -> bool:
	state = State.ATTACK
	_attack_is_skill = false
	_is_greatsword_charge = false
	_attack_style_id = PlayerProgress.STYLE_GREATSWORD
	_combo_limit = 2
	_combo_step = clampi(step, 1, 2)
	_combo_buffered = false
	_combo_reset_timer = 1.05

	var attack_durations := [0.58, 0.82]
	var hit_delays := [0.22, 0.34]
	var active_durations := [0.14, 0.18]
	var damage_multipliers := [1.35, 1.9]
	var force_bonus := [140.0, 220.0]
	var cooldowns := [0.18, 0.42]
	var hitbox_scales := [Vector2(0.72, 0.78), Vector2(0.88, 0.92)]
	var index := _combo_step - 1
	var selected_hitbox_scale: Vector2 = hitbox_scales[index]

	_attack_timer = float(attack_durations[index])
	_attack_recovery_cooldown = float(cooldowns[index])
	_attack_cooldown_timer = 0.0
	velocity.x *= 0.18 if _combo_step == 1 else 0.06
	_deactivate_attack_hitboxes()
	_attack_hit_delay = float(hit_delays[index])
	_attack_hit_triggered = false
	_pending_hitbox = greatsword_hitbox
	_pending_attack_position = Vector2(0.0, -28.0)
	_pending_attack_damage = int(floor(float(PlayerProgress.get_greatsword_attack(15)) * float(damage_multipliers[index]) + 0.5))
	_pending_attack_force = stats.knockback_force + float(force_bonus[index])
	_pending_attack_duration = float(active_durations[index])
	_pending_attack_stun = stats.hit_stun_time + (0.08 if _combo_step == 1 else 0.16)
	_pending_attack_scale = selected_hitbox_scale
	_pending_attack_release_pose = &""
	SoundManager.play_attack()
	visual.set_pose("greatsword_%d" % _combo_step, facing_dir)
	return true


func _start_greatsword_charge() -> bool:
	if not stats.spend_mp(greatsword_charge_mp_cost):
		return false
	state = State.ATTACK
	_attack_is_skill = true
	_is_greatsword_charge = true
	_attack_style_id = PlayerProgress.STYLE_GREATSWORD
	_combo_limit = 0
	_combo_step = 0
	_combo_buffered = false
	_combo_reset_timer = 0.0
	_attack_timer = 1.72
	_attack_recovery_cooldown = 0.5
	_attack_cooldown_timer = 0.0
	velocity.x *= 0.05
	_deactivate_attack_hitboxes()
	_attack_hit_delay = 1.0
	_attack_hit_triggered = false
	_pending_hitbox = greatsword_hitbox
	_pending_attack_position = Vector2(0.0, -28.0)
	_pending_attack_damage = int(floor(float(PlayerProgress.get_greatsword_attack(15)) * 2.8 + 0.5))
	_pending_attack_force = stats.knockback_force + 280.0
	_pending_attack_duration = 0.22
	_pending_attack_stun = stats.hit_stun_time + 0.22
	_pending_attack_scale = Vector2.ONE
	_pending_attack_release_pose = &"greatsword_release"
	SoundManager.play_skill()
	visual.set_pose("greatsword_charge", facing_dir)
	return true


func _start_selected_skill() -> bool:
	var skill_id := PlayerProgress.get_selected_skill_id()
	if skill_id == PlayerProgress.SKILL_TOAD_BURST and PlayerProgress.has_skill(PlayerProgress.SKILL_TOAD_BURST):
		return _start_toad_burst(PlayerProgress.STYLE_SHORT_SWORD)
	return _start_magic_bolt()


func _start_magic_bolt() -> bool:
	if not stats.spend_mp(magic_bolt_mp_cost):
		return false
	state = State.ATTACK
	_attack_is_skill = true
	_is_greatsword_charge = false
	_attack_style_id = PlayerProgress.STYLE_SHORT_SWORD
	_combo_limit = 0
	_clear_pending_basic_attack()
	_deactivate_attack_hitboxes()
	_combo_step = 0
	_combo_buffered = false
	_combo_reset_timer = 0.0
	_attack_timer = 0.24
	_attack_recovery_cooldown = 0.36
	_attack_cooldown_timer = 0.0
	velocity.x *= 0.22
	_fire_magic_bolt()
	SoundManager.play_skill()
	visual.set_pose("skill", facing_dir)
	return true


func _start_toad_burst(style_id: String = PlayerProgress.STYLE_SHORT_SWORD) -> bool:
	if not stats.spend_mp(toad_burst_mp_cost):
		return false
	state = State.ATTACK
	_attack_is_skill = true
	_is_greatsword_charge = false
	_attack_style_id = style_id
	_combo_limit = 0
	_clear_pending_basic_attack()
	_deactivate_attack_hitboxes()
	_combo_step = 0
	_combo_buffered = false
	_combo_reset_timer = 0.0
	_attack_timer = 0.38
	_attack_recovery_cooldown = 0.58
	_attack_cooldown_timer = 0.0
	velocity.x *= 0.12
	skill_hitbox.position = Vector2(42.0 * facing_dir, -27.0)
	skill_hitbox.activate(
		self,
		facing_dir,
		PlayerProgress.get_short_sword_attack(10) + skill_bonus_damage + 8,
		stats.knockback_force + 125.0,
		0.22,
		stats.hit_stun_time + 0.12
	)
	FeedbackUtil.spawn_text(self, "Burst", Color(0.76, 1.0, 0.56, 1.0), Vector2(0.0, -82.0))
	SoundManager.play_aoe_burst()
	visual.set_pose("skill", facing_dir)
	return true


func _fire_magic_bolt() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	var projectile = PLAYER_PROJECTILE_SCENE.instantiate() as Area2D
	parent.add_child(projectile)
	var origin := global_position + Vector2(28.0 * facing_dir, -34.0)
	projectile.call(
		"setup",
		self,
		origin,
		Vector2(float(facing_dir), 0.0),
		PlayerProgress.get_short_sword_attack(10) + 4,
		magic_bolt_speed,
		stats.knockback_force * 0.75,
		stats.hit_stun_time
	)


func _tick_attack(delta: float) -> void:
	if not _attack_is_skill and _combo_step < _combo_limit and Input.is_action_just_pressed("attack"):
		_combo_buffered = true
	if _pending_hitbox != null:
		_tick_pending_basic_attack(delta)
	_attack_timer -= delta
	var deceleration := stats.move_speed * 5.0
	if _attack_style_id == PlayerProgress.STYLE_GREATSWORD:
		deceleration = stats.move_speed * 2.4
	if _is_greatsword_charge:
		deceleration = stats.move_speed * 1.3
	velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)
	if _attack_timer <= 0.0:
		if not _attack_is_skill and _combo_buffered and _combo_step < _combo_limit:
			if _attack_style_id == PlayerProgress.STYLE_GREATSWORD:
				_start_greatsword_attack(_combo_step + 1)
			else:
				_start_basic_attack(_combo_step + 1)
			return
		_attack_cooldown_timer = _attack_recovery_cooldown
		_attack_is_skill = false
		_is_greatsword_charge = false
		_combo_buffered = false
		if _combo_limit > 0 and _combo_step >= _combo_limit:
			_combo_reset_timer = 0.0
			_combo_step = 0
		_clear_pending_basic_attack()
		_deactivate_attack_hitboxes()
		state = State.IDLE
		_update_locomotion_pose()


func _tick_pending_basic_attack(delta: float) -> void:
	if _attack_hit_triggered:
		return
	_attack_hit_delay -= delta
	if _attack_hit_delay > 0.0:
		return
	_attack_hit_triggered = true
	var target_hitbox := attack_hitbox if _pending_hitbox == null else _pending_hitbox
	target_hitbox.position = _pending_attack_position
	if target_hitbox == greatsword_hitbox:
		_apply_greatsword_hitbox_shape(_pending_attack_scale)
		target_hitbox.scale = Vector2.ONE
	else:
		target_hitbox.scale = _pending_attack_scale
	target_hitbox.activate(
		self,
		facing_dir,
		_pending_attack_damage,
		_pending_attack_force,
		_pending_attack_duration,
		_pending_attack_stun
	)
	if String(_pending_attack_release_pose).length() > 0:
		visual.set_pose(_pending_attack_release_pose, facing_dir)
	if _is_greatsword_charge:
		SoundManager.play_aoe_burst()


func _clear_pending_basic_attack() -> void:
	_attack_hit_delay = 0.0
	_attack_hit_triggered = true
	_pending_attack_position = Vector2.ZERO
	_pending_attack_damage = 0
	_pending_attack_force = 0.0
	_pending_attack_duration = 0.0
	_pending_attack_stun = 0.0
	_pending_attack_scale = Vector2.ONE
	_pending_attack_release_pose = &""
	_pending_hitbox = null


func _deactivate_attack_hitboxes() -> void:
	attack_hitbox.deactivate()
	skill_hitbox.deactivate()
	greatsword_hitbox.deactivate()
	attack_hitbox.scale = Vector2.ONE
	skill_hitbox.scale = Vector2.ONE
	greatsword_hitbox.scale = Vector2.ONE


func _apply_greatsword_hitbox_shape(hitbox_scale: Vector2) -> void:
	var polygon_shape := ConvexPolygonShape2D.new()
	var points := PackedVector2Array()
	var x_scale := maxf(0.1, hitbox_scale.x)
	var y_scale := maxf(0.1, hitbox_scale.y)
	var direction := -1.0 if facing_dir < 0 else 1.0
	for point in GREATSWORD_HITBOX_BASE_POINTS:
		points.append(Vector2(point.x * x_scale * direction, point.y * y_scale))
	polygon_shape.points = points
	greatsword_hitbox.collision_shape.shape = polygon_shape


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
	_attack_is_skill = false
	_is_greatsword_charge = false
	_combo_buffered = false
	_clear_pending_basic_attack()
	_deactivate_attack_hitboxes()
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
	_add_key_action("inventory", KEY_I)
	_add_key_action("map", KEY_M)
	_add_key_action("interact", KEY_E)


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
