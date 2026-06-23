class_name CombatStats
extends Node

signal hp_changed(current: int, maximum: int)
signal mp_changed(current: int, maximum: int)
signal sp_changed(current: int, maximum: int)
signal died

@export var max_hp: int = 100
@export var hp: int = 0
@export var max_mp: int = 50
@export var mp: int = 0
@export var max_sp: int = 30
@export var sp: int = 0
@export var attack: int = 10
@export var defense: int = 0
@export var move_speed: float = 220.0
@export var jump_velocity: float = 440.0
@export var attack_cooldown: float = 0.32
@export var hit_stun_time: float = 0.18
@export var knockback_force: float = 280.0
@export var mp_regen: float = 0.0
@export var sp_recovery_delay: float = 0.5
@export var sp_recovery_interval: float = 0.4
@export var sp_recovery_amount: int = 2

var _mp_regen_pool: float = 0.0
var _sp_recovery_delay_timer: float = 0.0
var _sp_recovery_pool: float = 0.0


func _ready() -> void:
	if hp <= 0 or hp > max_hp:
		hp = max_hp
	if max_mp <= 0:
		mp = 0
	elif mp <= 0 or mp > max_mp:
		mp = max_mp
	if max_sp <= 0:
		sp = 0
	elif sp <= 0 or sp > max_sp:
		sp = max_sp
	_emit_all()


func configure(
	new_max_hp: int,
	new_max_mp: int,
	new_attack: int,
	new_defense: int,
	new_move_speed: float,
	new_jump_velocity: float,
	new_attack_cooldown: float,
	new_hit_stun_time: float,
	new_knockback_force: float,
	new_mp_regen: float = 0.0
) -> void:
	max_hp = new_max_hp
	max_mp = new_max_mp
	attack = new_attack
	defense = new_defense
	move_speed = new_move_speed
	jump_velocity = new_jump_velocity
	attack_cooldown = new_attack_cooldown
	hit_stun_time = new_hit_stun_time
	knockback_force = new_knockback_force
	mp_regen = new_mp_regen
	reset()


func reset() -> void:
	hp = max_hp
	mp = max_mp if max_mp > 0 else 0
	sp = max_sp if max_sp > 0 else 0
	_mp_regen_pool = 0.0
	_sp_recovery_delay_timer = 0.0
	_sp_recovery_pool = 0.0
	_emit_all()


func set_hp(value: int) -> void:
	var previous_hp := hp
	hp = int(clamp(value, 0, max_hp))
	if hp != previous_hp:
		hp_changed.emit(hp, max_hp)
	if previous_hp > 0 and hp <= 0:
		died.emit()


func set_mp(value: int) -> void:
	var previous_mp := mp
	mp = int(clamp(value, 0, max_mp))
	if mp != previous_mp:
		mp_changed.emit(mp, max_mp)


func set_sp(value: int) -> void:
	var previous_sp := sp
	sp = int(clamp(value, 0, max_sp))
	if sp != previous_sp:
		sp_changed.emit(sp, max_sp)


func take_damage(raw_damage: int) -> int:
	if hp <= 0:
		return 0
	var actual_damage := raw_damage - defense
	if actual_damage < 1:
		actual_damage = 1
	set_hp(hp - actual_damage)
	return actual_damage


func spend_mp(amount: int) -> bool:
	if amount <= 0:
		return true
	if mp < amount:
		return false
	set_mp(mp - amount)
	return true


func spend_sp(amount: int) -> bool:
	if amount <= 0:
		return true
	if sp < amount:
		return false
	set_sp(sp - amount)
	return true


func delay_sp_recovery(delay: float = -1.0) -> void:
	_sp_recovery_delay_timer = sp_recovery_delay if delay < 0.0 else delay
	_sp_recovery_pool = 0.0


func regen_mp(delta: float) -> void:
	if mp_regen <= 0.0 or max_mp <= 0 or mp >= max_mp:
		return
	_mp_regen_pool += mp_regen * delta
	var regen_amount := int(floor(_mp_regen_pool))
	if regen_amount <= 0:
		return
	_mp_regen_pool -= regen_amount
	set_mp(min(max_mp, mp + regen_amount))


func regen_sp(delta: float) -> void:
	if max_sp <= 0 or sp >= max_sp:
		return
	if _sp_recovery_delay_timer > 0.0:
		_sp_recovery_delay_timer = max(0.0, _sp_recovery_delay_timer - delta)
		return

	_sp_recovery_pool += delta
	if _sp_recovery_pool < sp_recovery_interval:
		return
	var recovery_ticks := int(floor(_sp_recovery_pool / sp_recovery_interval))
	_sp_recovery_pool -= float(recovery_ticks) * sp_recovery_interval
	set_sp(min(max_sp, sp + sp_recovery_amount * recovery_ticks))


func _emit_all() -> void:
	hp_changed.emit(hp, max_hp)
	mp_changed.emit(mp, max_mp)
	sp_changed.emit(sp, max_sp)
