extends Node

signal changed

var max_hp_bonus: int = 0
var max_mp_bonus: int = 0
var attack_bonus: int = 0
var defense_bonus: int = 0
var move_speed_bonus: float = 0.0
var jump_velocity_bonus: float = 0.0
var mp_regen_bonus: float = 0.0
var claimed_rewards: Dictionary = {}


func _ready() -> void:
	reset_session()


func reset_session() -> void:
	_clear_bonus_values()
	claimed_rewards.clear()
	changed.emit()


func is_reward_claimed(reward_id: String) -> bool:
	return claimed_rewards.has(reward_id)


func claim_reward(reward_id: String, bonuses: Dictionary) -> bool:
	if is_reward_claimed(reward_id):
		return false

	claimed_rewards[reward_id] = true
	_add_bonus_values(bonuses)
	changed.emit()
	return true


func apply_to(stats: CombatStats) -> void:
	if stats == null:
		return

	stats.max_hp += max_hp_bonus
	stats.max_mp += max_mp_bonus
	stats.attack += attack_bonus
	stats.defense += defense_bonus
	stats.move_speed += move_speed_bonus
	stats.jump_velocity += jump_velocity_bonus
	stats.mp_regen += mp_regen_bonus
	stats.reset()


func apply_reward_to_stats(stats: CombatStats, bonuses: Dictionary) -> void:
	if stats == null:
		return

	var hp_bonus := int(bonuses.get("max_hp", 0))
	var mp_bonus := int(bonuses.get("max_mp", 0))
	stats.max_hp += hp_bonus
	stats.max_mp += mp_bonus
	stats.attack += int(bonuses.get("attack", 0))
	stats.defense += int(bonuses.get("defense", 0))
	stats.move_speed += float(bonuses.get("move_speed", 0.0))
	stats.jump_velocity += float(bonuses.get("jump_velocity", 0.0))
	stats.mp_regen += float(bonuses.get("mp_regen", 0.0))
	stats.set_hp(stats.hp + hp_bonus)
	stats.set_mp(stats.mp + mp_bonus)


func _clear_bonus_values() -> void:
	max_hp_bonus = 0
	max_mp_bonus = 0
	attack_bonus = 0
	defense_bonus = 0
	move_speed_bonus = 0.0
	jump_velocity_bonus = 0.0
	mp_regen_bonus = 0.0


func _add_bonus_values(bonuses: Dictionary) -> void:
	max_hp_bonus += int(bonuses.get("max_hp", 0))
	max_mp_bonus += int(bonuses.get("max_mp", 0))
	attack_bonus += int(bonuses.get("attack", 0))
	defense_bonus += int(bonuses.get("defense", 0))
	move_speed_bonus += float(bonuses.get("move_speed", 0.0))
	jump_velocity_bonus += float(bonuses.get("jump_velocity", 0.0))
	mp_regen_bonus += float(bonuses.get("mp_regen", 0.0))
