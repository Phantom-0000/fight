class_name CombatStats
extends Node

signal hp_changed(current: int, maximum: int)
signal mp_changed(current: int, maximum: int)
signal died

@export var max_hp: int = 100
@export var hp: int = 0
@export var max_mp: int = 50
@export var mp: int = 0
@export var attack: int = 10
@export var defense: int = 0
@export var move_speed: float = 220.0
@export var jump_velocity: float = 440.0
@export var attack_cooldown: float = 0.32
@export var hit_stun_time: float = 0.18
@export var knockback_force: float = 280.0
@export var mp_regen: float = 0.0

var _mp_regen_pool: float = 0.0


func _ready() -> void:
	if hp <= 0 or hp > max_hp:
		hp = max_hp
	if max_mp <= 0:
		mp = 0
	elif mp <= 0 or mp > max_mp:
		mp = max_mp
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
	_mp_regen_pool = 0.0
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


func regen_mp(delta: float) -> void:
	if mp_regen <= 0.0 or max_mp <= 0 or mp >= max_mp:
		return
	_mp_regen_pool += mp_regen * delta
	var regen_amount := int(floor(_mp_regen_pool))
	if regen_amount <= 0:
		return
	_mp_regen_pool -= regen_amount
	set_mp(min(max_mp, mp + regen_amount))


func _emit_all() -> void:
	hp_changed.emit(hp, max_hp)
	mp_changed.emit(mp, max_mp)
