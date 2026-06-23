class_name BossBullet
extends Area2D

const DamageInfo := preload("res://scripts/combat/damage_info.gd")

@export var radius: float = 11.0
@export var faction: String = "enemy"

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var source_actor: Node = null
var damage: int = 16
var knockback_force: float = 280.0
var hit_stun_time: float = 0.18

var _velocity: Vector2 = Vector2.RIGHT
var _lifetime: float = 2.4
var _hit_targets: Dictionary = {}
var _trail_color: Color = Color(0.56, 0.9, 0.46, 0.26)
var _core_color: Color = Color(0.72, 1.0, 0.48, 0.9)
var _shine_color: Color = Color(0.95, 1.0, 0.68, 0.85)


func setup(
	new_source_actor: Node,
	start_position: Vector2,
	direction: Vector2,
	new_damage: int,
	speed: float,
	new_knockback_force: float,
	new_hit_stun_time: float,
	new_radius: float = 11.0,
	new_core_color: Color = Color(0.72, 1.0, 0.48, 0.9),
	new_shine_color: Color = Color(0.95, 1.0, 0.68, 0.85),
	new_trail_color: Color = Color(0.56, 0.9, 0.46, 0.26)
) -> void:
	source_actor = new_source_actor
	global_position = start_position
	damage = new_damage
	knockback_force = new_knockback_force
	hit_stun_time = new_hit_stun_time
	radius = maxf(1.0, new_radius)
	_core_color = new_core_color
	_shine_color = new_shine_color
	_trail_color = new_trail_color
	_update_collision_radius()
	_velocity = direction.normalized() * speed
	if _velocity.length_squared() < 0.01:
		_velocity = Vector2.RIGHT * speed
	queue_redraw()


func _ready() -> void:
	monitoring = true
	monitorable = false
	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	global_position += _velocity * delta
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var direction := _velocity.normalized()
	var trail_start := -direction * radius * 1.2
	draw_circle(trail_start, radius * 0.7, _trail_color)
	draw_circle(Vector2.ZERO, radius, _core_color)
	draw_circle(direction * radius * 0.28, radius * 0.42, _shine_color)


func _on_area_entered(area: Area2D) -> void:
	if not monitoring or area == null or not area.has_method("receive_hit"):
		return

	var target_faction = area.get("faction")
	if target_faction != null and String(target_faction) == faction:
		return

	var target_id := area.get_instance_id()
	if _hit_targets.has(target_id):
		return
	_hit_targets[target_id] = true

	var info := DamageInfo.new()
	info.source = source_actor
	info.faction = faction
	info.damage = damage
	info.knockback_direction = _velocity.normalized()
	info.knockback_force = knockback_force
	info.hit_stun_time = hit_stun_time
	area.receive_hit(info)
	queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body == source_actor:
		return
	if body is StaticBody2D:
		queue_free()


func _update_collision_radius() -> void:
	if collision_shape == null or not collision_shape.shape is CircleShape2D:
		return
	var circle := (collision_shape.shape as CircleShape2D).duplicate() as CircleShape2D
	circle.radius = radius
	collision_shape.shape = circle
