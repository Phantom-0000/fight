extends Enemy

@export var dash_range: float = 250.0
@export var guard_range: float = 96.0
@export var guard_duration: float = 0.72
@export var guard_cooldown: float = 3.2
@export var guard_front_damage_multiplier: float = 0.35
@export var guard_min_raw_damage: int = 5
@export var dash_windup_time: float = 0.56
@export var dash_active_time: float = 0.28
@export var dash_recovery_time: float = 0.24
@export var dash_speed: float = 340.0
@export var combo_range: float = 96.0
@export var combo_windup_time: float = 0.54
@export var combo_hit_active_time: float = 0.12
@export var combo_gap_time: float = 0.18
@export var combo_recovery_time: float = 0.36
@export var combo_small_hitbox_size: Vector2 = Vector2(78.0, 38.0)
@export var combo_large_hitbox_size: Vector2 = Vector2(132.0, 58.0)
@export var combo_final_damage_bonus: int = 3

var _elite_action := ""
var _elite_phase := "windup"
var _elite_timer: float = 0.0
var _guard_cooldown_timer: float = 1.1
var _combo_hit_index: int = 0


func receive_hit(raw_info: Variant) -> void:
	var info := DamageInfo.from_variant(raw_info)
	var damage_info := info.to_dictionary()
	if state == State.DEAD:
		return

	var adjusted_damage := int(damage_info.get("damage", 0))
	if _elite_action == "guard" and _is_hit_from_front(damage_info):
		adjusted_damage = maxi(guard_min_raw_damage, int(round(float(adjusted_damage) * guard_front_damage_multiplier)))
		FeedbackUtil.spawn_text(self, "Guard", Color(0.78, 0.92, 1.0, 1.0), Vector2(0.0, -92.0))

	var actual_damage := stats.take_damage(adjusted_damage)
	if actual_damage > 0:
		FeedbackUtil.spawn_text(self, "%d" % actual_damage, Color(1.0, 0.12, 0.08, 1.0), Vector2(0.0, -72.0))
	if state == State.DEAD or stats.hp <= 0:
		return
	if actual_damage > 0:
		SoundManager.play_hit()
		visual.flash_hit()


func _run_ai() -> void:
	_guard_cooldown_timer = max(0.0, _guard_cooldown_timer - get_physics_process_delta_time())
	var player = get_tree().get_first_node_in_group("player")
	if player is Node2D and player.has_method("is_alive") and player.call("is_alive"):
		var player_position := (player as Node2D).global_position
		var to_player := player_position - global_position
		var near_height := absf(to_player.y) <= detection_height
		var within_home := absf(global_position.x - _home_position.x) <= leash_range
		var horizontal_distance := absf(to_player.x)

		if near_height and within_home and horizontal_distance <= chase_range:
			if horizontal_distance > 3.0:
				facing_dir = -1 if to_player.x < 0.0 else 1

			if _guard_cooldown_timer <= 0.0 and _attack_cooldown_timer > 0.18 and horizontal_distance <= guard_range:
				_start_guard()
			elif _attack_cooldown_timer <= 0.0 and horizontal_distance <= combo_range:
				_start_combo()
			elif _attack_cooldown_timer <= 0.0 and horizontal_distance <= dash_range:
				_start_dash_slash()
			else:
				state = State.CHASE
				if horizontal_distance > combo_range * 0.75:
					velocity.x = facing_dir * chase_speed
				else:
					velocity.x = 0.0
			return

	_patrol()


func _start_dash_slash() -> void:
	state = State.ATTACK
	_elite_action = "dash"
	_elite_phase = "windup"
	_elite_timer = dash_windup_time
	_attack_cooldown_timer = stats.attack_cooldown
	velocity.x = 0.0
	attack_hitbox.deactivate()
	_set_attack_shape(Vector2(74.0, 32.0))
	visual.set_pose("attack_windup", facing_dir)


func _start_combo() -> void:
	state = State.ATTACK
	_elite_action = "combo"
	_elite_phase = "windup"
	_elite_timer = combo_windup_time
	_combo_hit_index = 0
	_attack_cooldown_timer = stats.attack_cooldown + 0.42
	velocity.x = 0.0
	attack_hitbox.deactivate()
	visual.set_pose("attack_windup", facing_dir)


func _start_guard() -> void:
	state = State.ATTACK
	_elite_action = "guard"
	_elite_phase = "active"
	_elite_timer = guard_duration
	_guard_cooldown_timer = guard_cooldown
	velocity.x = 0.0
	attack_hitbox.deactivate()
	visual.set_pose("guard", facing_dir)


func _tick_attack(delta: float) -> void:
	match _elite_action:
		"dash":
			_tick_dash_slash(delta)
		"combo":
			_tick_combo(delta)
		"guard":
			_tick_guard(delta)
		_:
			super._tick_attack(delta)


func _tick_dash_slash(delta: float) -> void:
	_elite_timer -= delta
	if _elite_phase == "windup":
		velocity.x = 0.0
		visual.set_pose("attack_windup", facing_dir)
		if _elite_timer <= 0.0:
			_elite_phase = "active"
			_elite_timer = dash_active_time
			attack_hitbox.position = Vector2(46.0 * facing_dir, -28.0)
			attack_hitbox.activate(self, facing_dir, stats.attack + 2, stats.knockback_force + 35.0, dash_active_time, stats.hit_stun_time)
			SoundManager.play_enemy_attack()
			visual.set_pose("attack", facing_dir)
		return

	if _elite_phase == "active":
		velocity.x = float(facing_dir) * dash_speed
		visual.set_pose("attack", facing_dir)
		if _elite_timer <= 0.0:
			_elite_phase = "recovery"
			_elite_timer = dash_recovery_time
			attack_hitbox.deactivate()
		return

	velocity.x = move_toward(velocity.x, 0.0, dash_speed * 4.0 * delta)
	visual.set_pose("idle", facing_dir)
	if _elite_timer <= 0.0:
		_finish_elite_action()


func _tick_combo(delta: float) -> void:
	_elite_timer -= delta
	velocity.x = 0.0
	match _elite_phase:
		"windup":
			visual.set_pose("attack_windup", facing_dir)
			if _elite_timer <= 0.0:
				_start_combo_hit(1)
		"active":
			visual.set_pose("attack_%d" % _combo_hit_index, facing_dir)
			if _elite_timer <= 0.0:
				attack_hitbox.deactivate()
				if _combo_hit_index >= 3:
					_elite_phase = "recovery"
					_elite_timer = combo_recovery_time
				else:
					_elite_phase = "gap"
					_elite_timer = combo_gap_time
		"gap":
			visual.set_pose("attack_windup", facing_dir)
			if _elite_timer <= 0.0:
				_start_combo_hit(_combo_hit_index + 1)
		_:
			visual.set_pose("idle", facing_dir)
			if _elite_timer <= 0.0:
				_finish_elite_action()


func _start_combo_hit(hit_index: int) -> void:
	_combo_hit_index = clampi(hit_index, 1, 3)
	_elite_phase = "active"
	_elite_timer = combo_hit_active_time
	var hitbox_size := combo_large_hitbox_size if _combo_hit_index >= 3 else combo_small_hitbox_size
	var damage_bonus := combo_final_damage_bonus if _combo_hit_index >= 3 else 0
	var knockback_bonus := 45.0 if _combo_hit_index >= 3 else 0.0
	_set_attack_shape(hitbox_size)
	attack_hitbox.position = Vector2((hitbox_size.x * 0.5 + 4.0) * facing_dir, -28.0)
	attack_hitbox.activate(self, facing_dir, stats.attack + damage_bonus, stats.knockback_force + knockback_bonus, combo_hit_active_time, stats.hit_stun_time)
	SoundManager.play_enemy_attack()
	visual.set_pose("attack_%d" % _combo_hit_index, facing_dir)


func _tick_guard(delta: float) -> void:
	_elite_timer -= delta
	velocity.x = 0.0
	visual.set_pose("guard", facing_dir)
	if _elite_timer <= 0.0:
		_finish_elite_action()


func _finish_elite_action() -> void:
	_elite_action = ""
	_elite_phase = "windup"
	_combo_hit_index = 0
	attack_hitbox.deactivate()
	state = State.PATROL


func _set_attack_shape(size: Vector2) -> void:
	var hit_shape := attack_hitbox.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if hit_shape == null:
		return
	var shape := RectangleShape2D.new()
	shape.size = size
	hit_shape.shape = shape


func _is_hit_from_front(damage_info: Dictionary) -> bool:
	var source = damage_info.get("source", null)
	if source is Node2D:
		var source_delta := (source as Node2D).global_position.x - global_position.x
		if absf(source_delta) > 2.0:
			return source_delta * float(facing_dir) > 0.0

	var knockback_direction: Vector2 = damage_info.get("knockback_direction", Vector2.ZERO)
	if absf(knockback_direction.x) > 0.01:
		return knockback_direction.x * float(facing_dir) < 0.0
	return false


func _on_hp_changed(current: int, maximum: int) -> void:
	if health_bar == null:
		return
	health_bar.max_value = maximum
	health_bar.value = current
	health_bar.visible = current > 0
