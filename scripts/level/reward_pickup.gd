extends Area2D

signal picked_up(newly_claimed: bool, summary: String)

@export var reward_id: String = "level_01_clear_reward"
@export var reward_name: String = "Training Charm"
@export var max_hp_bonus: int = 0
@export var max_mp_bonus: int = 0
@export var attack_bonus: int = 0
@export var defense_bonus: int = 0
@export var move_speed_bonus: float = 0.0
@export var jump_velocity_bonus: float = 0.0
@export var mp_regen_bonus: float = 0.0
@export var unlock_skill_id: String = ""
@export var unlock_ability_id: String = ""
@export var unlock_world_flag_id: String = ""

@onready var visual: Node2D = $Visual

var _time: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	call_deferred("_pickup_existing_bodies")


func _process(delta: float) -> void:
	_time += delta
	visual.position.y = sin(_time * 3.0) * 4.0
	visual.rotation = sin(_time * 2.0) * 0.08


func reward_bonuses() -> Dictionary:
	return {
		"max_hp": max_hp_bonus,
		"max_mp": max_mp_bonus,
		"attack": attack_bonus,
		"defense": defense_bonus,
		"move_speed": move_speed_bonus,
		"jump_velocity": jump_velocity_bonus,
		"mp_regen": mp_regen_bonus,
	}


func reward_summary() -> String:
	var parts: Array[String] = []
	if max_hp_bonus != 0:
		parts.append("+%d HP" % max_hp_bonus)
	if max_mp_bonus != 0:
		parts.append("+%d MP" % max_mp_bonus)
	if attack_bonus != 0:
		parts.append("+%d ATK" % attack_bonus)
	if defense_bonus != 0:
		parts.append("+%d DEF" % defense_bonus)
	if move_speed_bonus != 0.0:
		parts.append("+%d SPD" % int(move_speed_bonus))
	if jump_velocity_bonus != 0.0:
		parts.append("+%d JUMP" % int(jump_velocity_bonus))
	if mp_regen_bonus != 0.0:
		parts.append("+%.1f MP Regen" % mp_regen_bonus)
	if not unlock_skill_id.is_empty():
		parts.append("Skill: %s" % PlayerProgress.get_skill_display_name(unlock_skill_id))
	if not unlock_ability_id.is_empty():
		parts.append("Ability: %s" % PlayerProgress.get_ability_display_name(unlock_ability_id))
	if not unlock_world_flag_id.is_empty():
		parts.append("Key Item: %s" % PlayerProgress.get_world_flag_display_name(unlock_world_flag_id))
	return ", ".join(parts)


func _pickup_existing_bodies() -> void:
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return

	var bonuses := reward_bonuses()
	var newly_claimed := PlayerProgress.claim_reward(reward_id, bonuses)
	if newly_claimed:
		if not unlock_skill_id.is_empty():
			PlayerProgress.unlock_skill(unlock_skill_id)
			PlayerProgress.set_selected_skill(unlock_skill_id)
		if not unlock_ability_id.is_empty():
			PlayerProgress.unlock_ability(unlock_ability_id)
		if not unlock_world_flag_id.is_empty():
			PlayerProgress.set_world_flag(unlock_world_flag_id)
	SoundManager.play_reward()
	picked_up.emit(newly_claimed, reward_summary())
	queue_free()
