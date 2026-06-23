class_name Enemy
extends CharacterBody2D

signal died(enemy)

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")
const DamageInfo := preload("res://scripts/combat/damage_info.gd")
const DamageModifier := preload("res://scripts/combat/damage_modifiers/damage_modifier.gd")
const ENEMY_AOE_SCENE := preload("res://scenes/attacks/EnemyAoe.tscn")
const BOSS_BULLET_SCENE := preload("res://scenes/attacks/BossBullet.tscn")

enum State {
	PATROL,
	CHASE,
	CAST,
	ATTACK,
	HURT,
	DEAD,
}

@export var display_name: String = "Enemy"
@export var soul_reward: int = 0
@export var max_hp: int = 40
@export var attack: int = 8
@export var defense: int = 1
@export var patrol_speed: float = 80.0
@export var chase_speed: float = 130.0
@export var attack_cooldown: float = 0.9
@export var hit_stun_time: float = 0.18
@export var knockback_force: float = 230.0
@export var patrol_distance: float = 110.0
@export var chase_range: float = 300.0
@export var detection_height: float = 85.0
@export var attack_range: float = 42.0
@export var attack_stop_buffer: float = 18.0
@export var melee_windup_time: float = -1.0
@export var melee_active_time: float = -1.0
@export var melee_recovery_time: float = -1.0
@export var melee_lunge_speed: float = -1.0
@export var leash_range: float = 380.0
@export var gravity: float = 980.0
@export var body_color: Color = Color(0.75, 0.24, 0.28, 1.0)
@export var accent_color: Color = Color(0.95, 0.84, 0.38, 1.0)
@export var creature_style: String = "humanoid"
@export var immune_to_knockback: bool = false
@export var has_aoe: bool = false
@export var aoe_targets_player: bool = false
@export var aoe_trigger_range: float = 0.0
@export var aoe_range: float = 112.0
@export var aoe_damage_bonus: int = 8
@export var aoe_cast_time: float = 1.25
@export var aoe_cooldown: float = 4.0
@export var has_projectile: bool = false
@export var projectile_range: float = 360.0
@export var projectile_cast_time: float = 0.45
@export var projectile_cooldown: float = 1.4
@export var projectile_speed: float = 330.0
@export var projectile_damage_bonus: int = 1
@export var projectile_radius: float = 9.0
@export var projectile_core_color: Color = Color(0.72, 0.92, 1.0, 0.9)
@export var projectile_shine_color: Color = Color(0.95, 1.0, 1.0, 0.9)
@export var projectile_trail_color: Color = Color(0.28, 0.64, 1.0, 0.28)

@onready var stats: CombatStats = $Stats
@onready var visual: ActorVisual = $Visual
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var attack_hitbox: Hitbox = $AttackHitbox
@onready var health_bar: ProgressBar = $HealthBar

var state := State.PATROL
var facing_dir: int = -1
var _home_position: Vector2
var _attack_timer: float = 0.0
var _hurt_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _aoe_cooldown_timer: float = 0.0
var _active_aoe: Node2D = null
var _pending_projectile_timer: float = 0.0
var _pending_projectile_target: Vector2 = Vector2.ZERO
var _pending_projectile_fired: bool = true
var _melee_attack_pending: bool = false
var _melee_hit_started: bool = false
var _melee_windup_timer: float = 0.0
var _melee_active_timer: float = 0.0
var _melee_total_timer: float = 0.0
var _melee_active_duration: float = 0.14
var _melee_lunge_velocity: float = 0.0
var _damage_modifiers: Array[DamageModifier] = []


func _ready() -> void:
	add_to_group("enemies")
	_home_position = global_position
	floor_snap_length = 6.0

	stats.configure(max_hp, 0, attack, defense, patrol_speed, 0.0, attack_cooldown, hit_stun_time, knockback_force)
	stats.died.connect(_die)
	stats.hp_changed.connect(_on_hp_changed)

	hurtbox.faction = "enemy"
	attack_hitbox.faction = "enemy"
	attack_hitbox.damage = stats.attack
	attack_hitbox.knockback_force = stats.knockback_force
	attack_hitbox.hit_stun_time = stats.hit_stun_time

	visual.body_color = body_color
	visual.accent_color = accent_color
	visual.is_enemy = true
	visual.creature_style = creature_style
	visual.set_pose("idle", facing_dir)
	refresh_damage_modifiers()
	_on_hp_changed(stats.hp, stats.max_hp)


func _physics_process(delta: float) -> void:
	_attack_cooldown_timer = max(0.0, _attack_cooldown_timer - delta)
	_aoe_cooldown_timer = max(0.0, _aoe_cooldown_timer - delta)

	if not is_on_floor():
		velocity.y += gravity * delta
	elif velocity.y > 0.0:
		velocity.y = 0.0

	match state:
		State.DEAD:
			velocity.x = 0.0
		State.HURT:
			_tick_hurt(delta)
		State.CAST:
			_tick_aoe_cast(delta)
		State.ATTACK:
			_tick_attack(delta)
		_:
			_run_ai()

	move_and_slide()

	if state != State.ATTACK and state != State.HURT and state != State.DEAD:
		_update_visual_pose()


func receive_hit(raw_info: Variant) -> void:
	var info := DamageInfo.from_variant(raw_info)
	if not can_receive_damage(info):
		return

	var modified_info := modify_incoming_damage(info)
	var final_damage := apply_damage(modified_info)
	on_damage_received(modified_info, final_damage)

	if is_dead_after_damage():
		return
	if final_damage <= 0:
		return
	if should_apply_hit_reaction(modified_info, final_damage):
		apply_hit_reaction(modified_info, final_damage)


func can_receive_damage(_info: DamageInfo) -> bool:
	return state != State.DEAD


func modify_incoming_damage(info: DamageInfo) -> DamageInfo:
	var modified_info := info
	for modifier in _get_applicable_damage_modifiers(modified_info):
		modified_info = modifier.modify(modified_info, self)
	return modified_info


func apply_damage(info: DamageInfo) -> int:
	var damage_info := info.to_dictionary()
	return stats.take_damage(int(damage_info.get("damage", 0)))


func on_damage_received(info: DamageInfo, final_damage: int) -> void:
	for modifier in _get_applicable_damage_modifiers(info):
		modifier.on_damage_received(info, self, final_damage)
	if final_damage > 0:
		FeedbackUtil.spawn_text(self, "%d" % final_damage, Color(1.0, 0.12, 0.08, 1.0), Vector2(0.0, -72.0))


func is_dead_after_damage() -> bool:
	return stats.hp <= 0


func should_apply_hit_reaction(info: DamageInfo, final_damage: int) -> bool:
	for modifier in _get_applicable_damage_modifiers(info):
		if not modifier.should_apply_hit_reaction(info, self, final_damage):
			return false
	return true


func apply_hit_reaction(info: DamageInfo, _final_damage: int) -> void:
	SoundManager.play_hit()

	if state == State.CAST and has_aoe:
		visual.flash_hit()
		visual.set_pose("cast", facing_dir)
		return

	var damage_info := info.to_dictionary()
	var knockback_direction: Vector2 = damage_info.get("knockback_direction", Vector2(float(-facing_dir), 0.0))
	var force := float(damage_info.get("knockback_force", stats.knockback_force))
	if immune_to_knockback:
		velocity.x = 0.0
	else:
		velocity.x = knockback_direction.x * force
		velocity.y = -110.0
	_hurt_timer = float(damage_info.get("hit_stun_time", stats.hit_stun_time))
	state = State.HURT
	_pending_projectile_fired = true
	_melee_attack_pending = false
	_melee_hit_started = false
	attack_hitbox.deactivate()
	visual.flash_hit()
	visual.set_pose("hurt", facing_dir)
	for modifier in _get_applicable_damage_modifiers(info):
		modifier.on_hit_reaction_applied(info, self, _final_damage)


func refresh_damage_modifiers() -> void:
	_damage_modifiers.clear()

	var container := get_node_or_null("DamageModifiers")
	if container != null:
		_append_damage_modifiers_from(container)
	_append_damage_modifiers_from(self)


func _append_damage_modifiers_from(parent: Node) -> void:
	for child in parent.get_children():
		if child is DamageModifier and not _damage_modifiers.has(child):
			_damage_modifiers.append(child)


func _get_applicable_damage_modifiers(info: DamageInfo) -> Array[DamageModifier]:
	var applicable: Array[DamageModifier] = []
	for modifier in _damage_modifiers:
		if modifier.applies_to(info, self):
			applicable.append(modifier)
	return applicable


func _run_ai() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player is Node2D and player.has_method("is_alive") and player.call("is_alive"):
		var player_position := (player as Node2D).global_position
		var to_player := player_position - global_position
		var near_height: bool = absf(to_player.y) <= detection_height
		var within_home: bool = absf(global_position.x - _home_position.x) <= leash_range
		var horizontal_distance := absf(to_player.x)

		if near_height and within_home and horizontal_distance <= chase_range:
			if horizontal_distance > 3.0:
				facing_dir = -1 if to_player.x < 0.0 else 1

			var melee_start_range := attack_range + attack_stop_buffer
			var aoe_start_range := aoe_trigger_range if aoe_trigger_range > 0.0 else aoe_range
			if has_aoe and _aoe_cooldown_timer <= 0.0 and horizontal_distance <= aoe_start_range:
				_start_aoe_cast(player as Node2D)
			elif has_projectile and _attack_cooldown_timer <= 0.0 and horizontal_distance <= projectile_range:
				_start_projectile_attack(player_position)
			elif horizontal_distance <= melee_start_range:
				velocity.x = 0.0
				if _attack_cooldown_timer <= 0.0:
					_start_attack()
				else:
					state = State.CHASE
			else:
				state = State.CHASE
				velocity.x = facing_dir * chase_speed
			return

	_patrol()


func _patrol() -> void:
	state = State.PATROL
	var left_edge := _home_position.x - patrol_distance
	var right_edge := _home_position.x + patrol_distance
	if global_position.x <= left_edge:
		facing_dir = 1
	elif global_position.x >= right_edge:
		facing_dir = -1
	velocity.x = facing_dir * patrol_speed


func _start_attack() -> void:
	state = State.ATTACK
	_attack_cooldown_timer = stats.attack_cooldown
	_pending_projectile_fired = true
	velocity.x = 0.0
	attack_hitbox.position = Vector2(30.0 * facing_dir, -27.0)
	if _uses_melee_windup():
		var profile := _get_melee_attack_profile()
		_melee_windup_timer = float(profile.get("windup", 0.4))
		_melee_active_duration = float(profile.get("active", 0.14))
		_melee_active_timer = _melee_active_duration
		_melee_total_timer = _melee_windup_timer + _melee_active_duration + float(profile.get("recovery", 0.2))
		_melee_lunge_velocity = float(profile.get("lunge", 0.0))
		_melee_attack_pending = true
		_melee_hit_started = false
		_attack_timer = _melee_total_timer
		attack_hitbox.deactivate()
		visual.set_pose(_get_melee_windup_pose(), facing_dir)
	else:
		_melee_attack_pending = false
		_melee_hit_started = true
		_attack_timer = 0.32
		attack_hitbox.activate(self, facing_dir, stats.attack, stats.knockback_force, 0.14, stats.hit_stun_time)
		SoundManager.play_enemy_attack()
		visual.set_pose("attack", facing_dir)


func _start_projectile_attack(target_position: Vector2) -> void:
	state = State.ATTACK
	_attack_timer = projectile_cast_time + 0.32
	_attack_cooldown_timer = projectile_cooldown
	_pending_projectile_timer = projectile_cast_time
	_pending_projectile_target = target_position
	_pending_projectile_fired = false
	velocity.x = 0.0
	attack_hitbox.deactivate()
	visual.set_pose("cast", facing_dir)
	SoundManager.play_aoe_cast()


func _fire_projectile() -> void:
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	var bullet = BOSS_BULLET_SCENE.instantiate() as Area2D
	parent.add_child(bullet)
	var start_position := global_position + Vector2(32.0 * facing_dir, -34.0)
	var direction := _pending_projectile_target - start_position
	if direction.length_squared() < 0.01:
		direction = Vector2(float(facing_dir), 0.0)
	bullet.call(
		"setup",
		self,
		start_position,
		direction.normalized(),
		stats.attack + projectile_damage_bonus,
		projectile_speed,
		stats.knockback_force,
		stats.hit_stun_time,
		projectile_radius,
		projectile_core_color,
		projectile_shine_color,
		projectile_trail_color
	)
	SoundManager.play_enemy_attack()


func _start_aoe_cast(target: Node2D = null) -> void:
	if _active_aoe != null and is_instance_valid(_active_aoe):
		return

	state = State.CAST
	_aoe_cooldown_timer = aoe_cooldown
	velocity.x = 0.0
	attack_hitbox.deactivate()
	visual.set_pose("cast", facing_dir)
	SoundManager.play_aoe_cast()

	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	var aoe = ENEMY_AOE_SCENE.instantiate() as Node2D
	parent.add_child(aoe)
	if aoe_targets_player and target != null:
		aoe.global_position = target.global_position + Vector2(0.0, -22.0)
	else:
		aoe.global_position = global_position + Vector2(0.0, -22.0)
	aoe.call(
		"setup",
		self,
		aoe_range,
		stats.attack + aoe_damage_bonus,
		stats.knockback_force + 70.0,
		stats.hit_stun_time + 0.16,
		aoe_cast_time
	)
	aoe.connect("detonated", Callable(self, "_on_aoe_detonated"))
	_active_aoe = aoe


func _tick_aoe_cast(_delta: float) -> void:
	velocity.x = 0.0
	visual.set_pose("cast", facing_dir)
	if _active_aoe == null or not is_instance_valid(_active_aoe):
		state = State.PATROL


func _on_aoe_detonated() -> void:
	if state == State.DEAD:
		return
	_active_aoe = null
	state = State.ATTACK
	_attack_timer = 0.42
	visual.set_pose("skill", facing_dir)


func _tick_attack(delta: float) -> void:
	if _melee_attack_pending:
		_tick_melee_attack(delta)
		return

	if not _pending_projectile_fired:
		_pending_projectile_timer -= delta
		visual.set_pose("cast", facing_dir)
		if _pending_projectile_timer <= 0.0:
			_pending_projectile_fired = true
			_fire_projectile()

	_attack_timer -= delta
	velocity.x = 0.0
	if _attack_timer <= 0.0:
		_pending_projectile_fired = true
		state = State.PATROL


func _tick_melee_attack(delta: float) -> void:
	_melee_total_timer -= delta
	_attack_timer = _melee_total_timer

	if not _melee_hit_started:
		_melee_windup_timer -= delta
		velocity.x = 0.0
		visual.set_pose(_get_melee_windup_pose(), facing_dir)
		if _melee_windup_timer <= 0.0:
			_melee_hit_started = true
			_melee_active_timer = _melee_active_duration
			attack_hitbox.position = Vector2(30.0 * facing_dir, -27.0)
			attack_hitbox.activate(self, facing_dir, stats.attack, stats.knockback_force, _melee_active_duration, stats.hit_stun_time)
			SoundManager.play_enemy_attack()
			visual.set_pose("attack", facing_dir)
		return

	if _melee_active_timer > 0.0:
		_melee_active_timer -= delta
		velocity.x = facing_dir * _melee_lunge_velocity
		visual.set_pose("attack", facing_dir)
	else:
		velocity.x = 0.0
		visual.set_pose("idle", facing_dir)

	if _melee_total_timer <= 0.0:
		_melee_attack_pending = false
		_melee_hit_started = false
		attack_hitbox.deactivate()
		state = State.PATROL


func _tick_hurt(delta: float) -> void:
	_hurt_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, chase_speed * 3.0 * delta)
	if _hurt_timer <= 0.0:
		state = State.PATROL


func _update_visual_pose() -> void:
	var pose_name := "run" if abs(velocity.x) > 5.0 else "idle"
	visual.set_pose(pose_name, facing_dir)


func _on_hp_changed(current: int, maximum: int) -> void:
	if health_bar == null:
		return
	health_bar.max_value = maximum
	health_bar.value = current
	health_bar.visible = current > 0 and current < maximum


func _die() -> void:
	if state == State.DEAD:
		return
	state = State.DEAD
	velocity = Vector2.ZERO
	_pending_projectile_fired = true
	_melee_attack_pending = false
	_melee_hit_started = false
	attack_hitbox.deactivate()
	if _active_aoe != null and is_instance_valid(_active_aoe):
		_active_aoe.queue_free()
		_active_aoe = null
	collision_shape.set_deferred("disabled", true)
	hurtbox.set_deferred("monitorable", false)
	hurtbox.set_deferred("monitoring", false)
	health_bar.hide()
	visual.set_pose("dead", facing_dir)
	FeedbackUtil.spawn_text(self, "Down", Color(0.85, 0.9, 0.95, 1.0), Vector2(0.0, -70.0))
	SoundManager.play_enemy_down()
	died.emit(self)
	set_physics_process(false)


func _uses_melee_windup() -> bool:
	if has_projectile:
		return false
	if has_aoe and aoe_targets_player:
		return false
	return true


func _get_melee_attack_profile() -> Dictionary:
	var profile := {
		"windup": 0.42,
		"active": 0.13,
		"recovery": 0.2,
		"lunge": 70.0,
	}
	match creature_style:
		"fox":
			profile = {
				"windup": 0.34,
				"active": 0.11,
				"recovery": 0.18,
				"lunge": 115.0,
			}
		"boar":
			profile = {
				"windup": 0.58,
				"active": 0.16,
				"recovery": 0.24,
				"lunge": 175.0,
			}
		"lizard":
			profile = {
				"windup": 0.46,
				"active": 0.14,
				"recovery": 0.22,
				"lunge": 95.0,
			}
		"shell":
			profile = {
				"windup": 0.68,
				"active": 0.17,
				"recovery": 0.3,
				"lunge": 58.0,
			}
		"spore":
			profile = {
				"windup": 0.72,
				"active": 0.12,
				"recovery": 0.26,
				"lunge": 0.0,
			}

	if melee_windup_time >= 0.0:
		profile["windup"] = melee_windup_time
	if melee_active_time >= 0.0:
		profile["active"] = melee_active_time
	if melee_recovery_time >= 0.0:
		profile["recovery"] = melee_recovery_time
	if melee_lunge_speed >= 0.0:
		profile["lunge"] = melee_lunge_speed
	return profile


func _get_melee_windup_pose() -> StringName:
	match creature_style:
		"fox":
			return &"attack_windup_fox"
		"boar":
			return &"attack_windup_boar"
		"lizard":
			return &"attack_windup_lizard"
		_:
			return &"attack_windup"
