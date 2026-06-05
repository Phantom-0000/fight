extends Area2D

signal picked_up(newly_claimed: bool, summary: String)

@export var reward_id: String = "level_01_clear_reward"
@export var reward_name: String = "Training Charm"
@export var max_hp_bonus: int = 10
@export var max_mp_bonus: int = 10
@export var attack_bonus: int = 2
@export var defense_bonus: int = 1
@export var move_speed_bonus: float = 0.0
@export var jump_velocity_bonus: float = 0.0
@export var mp_regen_bonus: float = 0.0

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
		PlayerProgress.apply_reward_to_stats(body.get_node("Stats"), bonuses)
	SoundManager.play_reward()
	picked_up.emit(newly_claimed, reward_summary())
	queue_free()
