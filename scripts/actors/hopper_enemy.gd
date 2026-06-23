extends Enemy

@export var leap_windup_time: float = 0.5
@export var leap_active_time: float = 0.36
@export var leap_recovery_time: float = 0.24
@export var leap_speed: float = 245.0
@export var leap_up_velocity: float = -205.0

var _leap_windup_timer: float = 0.0
var _leap_active_timer: float = 0.0
var _leap_recovery_timer: float = 0.0
var _leap_started: bool = false


func _start_attack() -> void:
	state = State.ATTACK
	_attack_cooldown_timer = stats.attack_cooldown
	_pending_projectile_fired = true
	_melee_attack_pending = false
	_melee_hit_started = false
	_leap_windup_timer = leap_windup_time
	_leap_active_timer = leap_active_time
	_leap_recovery_timer = leap_recovery_time
	_leap_started = false
	velocity.x = 0.0
	attack_hitbox.deactivate()
	visual.set_pose("attack_windup", facing_dir)


func _tick_attack(delta: float) -> void:
	if not _leap_started:
		_leap_windup_timer -= delta
		velocity.x = 0.0
		visual.set_pose("attack_windup", facing_dir)
		if _leap_windup_timer <= 0.0:
			_leap_started = true
			velocity.x = float(facing_dir) * leap_speed
			if is_on_floor():
				velocity.y = leap_up_velocity
			attack_hitbox.position = Vector2(34.0 * facing_dir, -28.0)
			attack_hitbox.activate(self, facing_dir, stats.attack, stats.knockback_force, leap_active_time, stats.hit_stun_time)
			SoundManager.play_enemy_attack()
			visual.set_pose("attack", facing_dir)
		return

	if _leap_active_timer > 0.0:
		_leap_active_timer -= delta
		velocity.x = float(facing_dir) * leap_speed
		visual.set_pose("attack", facing_dir)
		if _leap_active_timer <= 0.0:
			attack_hitbox.deactivate()
		return

	_leap_recovery_timer -= delta
	velocity.x = move_toward(velocity.x, 0.0, chase_speed * 4.0 * delta)
	visual.set_pose("idle", facing_dir)
	if _leap_recovery_timer <= 0.0:
		_leap_started = false
		state = State.PATROL
