extends Node2D

signal detonated

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")
const DamageInfo := preload("res://scripts/combat/damage_info.gd")

var source_actor: Node2D = null
var radius: float = 120.0
var damage: int = 20
var knockback_force: float = 320.0
var hit_stun_time: float = 0.34
var cast_time: float = 1.25

var _remaining_cast: float = 1.25
var _remaining_impact: float = 0.28
var _detonated: bool = false
var _pulse_time: float = 0.0
var _warning_fill_color := Color(1.0, 0.12, 0.08, 0.18)
var _warning_ring_color := Color(1.0, 0.38, 0.24, 0.62)
var _progress_color := Color(1.0, 0.95, 0.55, 0.9)
var _impact_fill_color := Color(1.0, 0.12, 0.08, 0.36)
var _impact_ring_color := Color(1.0, 0.85, 0.55, 0.9)


func setup(
	new_source_actor: Node2D,
	new_radius: float,
	new_damage: int,
	new_knockback_force: float,
	new_hit_stun_time: float,
	new_cast_time: float,
	colors: Dictionary = {}
) -> void:
	source_actor = new_source_actor
	radius = new_radius
	damage = new_damage
	knockback_force = new_knockback_force
	hit_stun_time = new_hit_stun_time
	cast_time = max(0.05, new_cast_time)
	_remaining_cast = cast_time
	_warning_fill_color = Color(1.0, 0.12, 0.08, 0.18)
	_warning_ring_color = Color(1.0, 0.38, 0.24, 0.62)
	_progress_color = Color(1.0, 0.95, 0.55, 0.9)
	_impact_fill_color = Color(1.0, 0.12, 0.08, 0.36)
	_impact_ring_color = Color(1.0, 0.85, 0.55, 0.9)
	if not colors.is_empty():
		_warning_fill_color = colors.get("warning_fill", _warning_fill_color)
		_warning_ring_color = colors.get("warning_ring", _warning_ring_color)
		_progress_color = colors.get("progress", _progress_color)
		_impact_fill_color = colors.get("impact_fill", _impact_fill_color)
		_impact_ring_color = colors.get("impact_ring", _impact_ring_color)
	queue_redraw()


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	_pulse_time += delta
	if _detonated:
		_remaining_impact -= delta
		if _remaining_impact <= 0.0:
			queue_free()
	else:
		_remaining_cast -= delta
		if _remaining_cast <= 0.0:
			_detonate()
	queue_redraw()


func _draw() -> void:
	if _detonated:
		draw_circle(Vector2.ZERO, radius, _impact_fill_color)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, _impact_ring_color, 5.0)
		return

	var pulse := 0.04 * sin(_pulse_time * 8.0)
	var fill_alpha := 0.18 + pulse
	var progress := 1.0 - (_remaining_cast / cast_time)
	var fill_color := _warning_fill_color
	fill_color.a = fill_alpha
	draw_circle(Vector2.ZERO, radius, fill_color)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, _warning_ring_color, 3.0)
	draw_arc(Vector2.ZERO, radius * 0.72, -PI * 0.5, -PI * 0.5 + TAU * progress, 36, _progress_color, 4.0)


func _detonate() -> void:
	if _detonated:
		return
	_detonated = true
	SoundManager.play_aoe_burst()
	_apply_damage()
	if source_actor != null and is_instance_valid(source_actor):
		FeedbackUtil.spawn_text(source_actor, "AOE", Color(1.0, 0.12, 0.08, 1.0), Vector2(0.0, -92.0))
	detonated.emit()


func _apply_damage() -> void:
	for target in get_tree().get_nodes_in_group("player"):
		if not target is Node2D:
			continue
		if target.has_method("is_alive") and not target.call("is_alive"):
			continue

		var target_center := (target as Node2D).global_position + Vector2(0.0, -22.0)
		if global_position.distance_to(target_center) > radius:
			continue

		var direction := target_center - global_position
		if direction.length_squared() < 0.01:
			direction = Vector2.RIGHT
			if source_actor != null and source_actor.get("facing_dir") != null:
				direction.x = float(source_actor.get("facing_dir"))
		else:
			direction = direction.normalized()

		var info := DamageInfo.new()
		info.source = source_actor
		info.faction = "enemy"
		info.damage = damage
		info.knockback_direction = direction
		info.knockback_force = knockback_force
		info.hit_stun_time = hit_stun_time
		info.ignore_invincible = true
		target.call("receive_hit", info)
