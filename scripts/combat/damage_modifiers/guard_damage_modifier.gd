class_name GuardDamageModifier
extends "res://scripts/combat/damage_modifiers/damage_modifier.gd"

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")

@export_range(0.0, 360.0, 1.0) var front_arc_degrees: float = 180.0
@export var source_horizontal_min_distance: float = 2.0
@export var damage_multiplier: float = 0.5
@export var knockback_multiplier: float = 1.0
@export var hitstun_multiplier: float = 1.0
@export var use_fixed_hitstun: bool = false
@export var fixed_hitstun_time: float = 0.0
@export var min_damage: int = 1
@export var show_guard_text: bool = true
@export var guard_text: String = "Guard"
@export var guard_text_color: Color = Color(0.78, 0.92, 1.0, 1.0)
@export var guard_text_offset: Vector2 = Vector2(0.0, -92.0)
@export var suppress_hit_reaction: bool = false
@export var zero_velocity_x_after_reaction: bool = false
@export var zero_grounded_velocity_y_after_reaction: bool = false


func applies_to(info: DamageInfo, receiver: Node) -> bool:
	return _is_hit_from_front(info, receiver)


func modify(info: DamageInfo, receiver: Node) -> DamageInfo:
	if not applies_to(info, receiver):
		return info

	var modified := DamageInfo.from_variant(info.to_dictionary())
	modified.damage = maxi(min_damage, int(round(float(modified.damage) * damage_multiplier)))
	modified.knockback_force *= knockback_multiplier
	if use_fixed_hitstun:
		modified.hit_stun_time = fixed_hitstun_time
	else:
		modified.hit_stun_time *= hitstun_multiplier
	return modified


func on_damage_received(info: DamageInfo, receiver: Node, final_damage: int) -> void:
	if not show_guard_text or final_damage <= 0 or not applies_to(info, receiver):
		return
	var receiver_2d := receiver as Node2D
	if receiver_2d == null:
		return
	FeedbackUtil.spawn_text(receiver_2d, guard_text, guard_text_color, guard_text_offset)


func should_apply_hit_reaction(info: DamageInfo, receiver: Node, _final_damage: int) -> bool:
	if applies_to(info, receiver) and suppress_hit_reaction:
		return false
	return true


func on_hit_reaction_applied(info: DamageInfo, receiver: Node, _final_damage: int) -> void:
	if not applies_to(info, receiver):
		return
	var body := receiver as CharacterBody2D
	if body == null:
		return
	if zero_velocity_x_after_reaction:
		body.velocity.x = 0.0
	if zero_grounded_velocity_y_after_reaction and body.is_on_floor():
		body.velocity.y = 0.0


func _is_hit_from_front(info: DamageInfo, receiver: Node) -> bool:
	var receiver_2d := receiver as Node2D
	if receiver_2d == null:
		return false

	var forward := _get_receiver_forward(receiver)
	var source := info.source
	if source is Node2D:
		var to_source := (source as Node2D).global_position - receiver_2d.global_position
		if absf(to_source.x) > source_horizontal_min_distance:
			return _is_direction_inside_front_arc(to_source.normalized(), forward)

	var knockback_direction := info.knockback_direction
	if absf(knockback_direction.x) > 0.01:
		return _is_direction_inside_front_arc(-knockback_direction.normalized(), forward)

	return false


func _get_receiver_forward(receiver: Node) -> Vector2:
	var facing_value = receiver.get("facing_dir")
	if facing_value is int or facing_value is float:
		return Vector2(-1.0 if float(facing_value) < 0.0 else 1.0, 0.0)
	return Vector2.RIGHT


func _is_direction_inside_front_arc(direction: Vector2, forward: Vector2) -> bool:
	var clamped_arc := clampf(front_arc_degrees, 0.0, 360.0)
	var threshold := cos(deg_to_rad(clamped_arc * 0.5))
	return direction.dot(forward.normalized()) >= threshold - 0.0001
