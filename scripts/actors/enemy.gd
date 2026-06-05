class_name Enemy
extends CharacterBody2D

signal died(enemy)

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")
const ENEMY_AOE_SCENE := preload("res://scenes/attacks/EnemyAoe.tscn")

enum State {
	PATROL,
	CHASE,
	CAST,
	ATTACK,
	HURT,
	DEAD,
}

@export var display_name: String = "Enemy"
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
@export var attack_range: float = 42.0
@export var attack_stop_buffer: float = 18.0
@export var leash_range: float = 380.0
@export var gravity: float = 980.0
@export var body_color: Color = Color(0.75, 0.24, 0.28, 1.0)
@export var accent_color: Color = Color(0.95, 0.84, 0.38, 1.0)
@export var creature_style: String = "humanoid"
@export var immune_to_knockback: bool = false
@export var has_aoe: bool = false
@export var aoe_range: float = 112.0
@export var aoe_damage_bonus: int = 8
@export var aoe_cast_time: float = 1.25
@export var aoe_cooldown: float = 4.0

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


func receive_hit(damage_info: Dictionary) -> void:
	if state == State.DEAD:
		return

	var actual_damage := stats.take_damage(int(damage_info.get("damage", 0)))
	if actual_damage > 0:
		FeedbackUtil.spawn_text(self, "%d" % actual_damage, Color(1.0, 0.12, 0.08, 1.0), Vector2(0.0, -72.0))
	if stats.hp <= 0:
		return
	if actual_damage > 0:
		SoundManager.play_hit()

	if state == State.CAST and has_aoe:
		visual.flash_hit()
		visual.set_pose("cast", facing_dir)
		return

	var knockback_direction: Vector2 = damage_info.get("knockback_direction", Vector2(float(-facing_dir), 0.0))
	var force := float(damage_info.get("knockback_force", stats.knockback_force))
	if immune_to_knockback:
		velocity.x = 0.0
	else:
		velocity.x = knockback_direction.x * force
		velocity.y = -110.0
	_hurt_timer = float(damage_info.get("hit_stun_time", stats.hit_stun_time))
	state = State.HURT
	attack_hitbox.deactivate()
	visual.flash_hit()
	visual.set_pose("hurt", facing_dir)


func _run_ai() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player is Node2D and player.has_method("is_alive") and player.call("is_alive"):
		var player_position := (player as Node2D).global_position
		var to_player := player_position - global_position
		var near_height: bool = absf(to_player.y) <= 85.0
		var within_home: bool = absf(global_position.x - _home_position.x) <= leash_range
		var horizontal_distance := absf(to_player.x)

		if near_height and within_home and horizontal_distance <= chase_range:
			if horizontal_distance > 3.0:
				facing_dir = -1 if to_player.x < 0.0 else 1

			var melee_start_range := attack_range + attack_stop_buffer
			if has_aoe and _aoe_cooldown_timer <= 0.0 and horizontal_distance <= aoe_range:
				_start_aoe_cast()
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
	_attack_timer = 0.32
	_attack_cooldown_timer = stats.attack_cooldown
	velocity.x = 0.0
	attack_hitbox.position = Vector2(30.0 * facing_dir, -27.0)
	attack_hitbox.activate(self, facing_dir, stats.attack, stats.knockback_force, 0.14, stats.hit_stun_time)
	SoundManager.play_enemy_attack()
	visual.set_pose("attack", facing_dir)


func _start_aoe_cast() -> void:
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
	_attack_timer -= delta
	velocity.x = 0.0
	if _attack_timer <= 0.0:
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
