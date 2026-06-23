class_name Hitbox
extends Area2D

const DamageInfo := preload("res://scripts/combat/damage_info.gd")

@export var faction: String = "neutral"
@export var damage: int = 1
@export var knockback_force: float = 260.0
@export var hit_stun_time: float = 0.16
@export var active_time: float = 0.12

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var owner_actor: Node = null
var _remaining_time: float = 0.0
var _active_damage: int = 1
var _active_force: float = 260.0
var _active_stun: float = 0.16
var _active_facing: int = 1
var _hit_targets: Dictionary = {}


func _ready() -> void:
	monitoring = false
	monitorable = false
	if collision_shape != null:
		collision_shape.disabled = true
	area_entered.connect(_on_area_entered)
	set_physics_process(false)


func activate(
	source: Node,
	facing: int,
	damage_override: int = -1,
	force_override: float = -1.0,
	duration_override: float = -1.0,
	stun_override: float = -1.0
) -> void:
	owner_actor = source
	_active_facing = -1 if facing < 0 else 1
	_active_damage = damage if damage_override < 0 else damage_override
	_active_force = knockback_force if force_override < 0.0 else force_override
	_active_stun = hit_stun_time if stun_override < 0.0 else stun_override
	_remaining_time = active_time if duration_override < 0.0 else duration_override
	_hit_targets.clear()

	if collision_shape != null:
		collision_shape.set_deferred("disabled", false)
	monitoring = true
	set_physics_process(true)
	call_deferred("_hit_existing_overlaps")


func deactivate() -> void:
	_remaining_time = 0.0
	monitoring = false
	set_physics_process(false)
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)


func _physics_process(delta: float) -> void:
	_remaining_time -= delta
	if _remaining_time <= 0.0:
		deactivate()


func _hit_existing_overlaps() -> void:
	if not monitoring:
		return
	for area in get_overlapping_areas():
		_on_area_entered(area)


func _on_area_entered(area: Area2D) -> void:
	if not monitoring or area == null or not area.has_method("receive_hit"):
		return
	if owner_actor != null and area is Node:
		if owner_actor == area or owner_actor.is_ancestor_of(area):
			return

	var target_faction = area.get("faction")
	if target_faction != null and String(target_faction) == faction:
		return

	var target_id := area.get_instance_id()
	if _hit_targets.has(target_id):
		return
	_hit_targets[target_id] = true

	var knockback_direction := Vector2(float(_active_facing), 0.0)
	if owner_actor is Node2D and area is Node2D:
		var delta_position := (area as Node2D).global_position - (owner_actor as Node2D).global_position
		if abs(delta_position.x) > 0.01:
			knockback_direction.x = -1.0 if delta_position.x < 0.0 else 1.0

	var info := DamageInfo.new()
	info.source = owner_actor
	info.faction = faction
	info.damage = _active_damage
	info.knockback_direction = knockback_direction
	info.knockback_force = _active_force
	info.hit_stun_time = _active_stun
	area.receive_hit(info)
