class_name MoleSpike
extends Node2D

@export var radius: float = 35.0

var _source: Node = null
var _damage: int = 0
var _force: float = 0.0
var _stun: float = 0.0
var _windup: float = 0.0
var _max_windup: float = 1.0
var _active_timer: float = 0.2
var _state: int = 0 

@onready var hitbox: Hitbox = $Hitbox

func setup(source: Node, damage: int, force: float, stun: float, windup: float) -> void:
	_source = source
	_damage = damage
	_force = force
	_stun = stun
	_windup = windup
	_max_windup = windup
	hitbox.faction = "enemy"
	if hitbox.collision_shape and hitbox.collision_shape.shape is CircleShape2D:
		var circle = (hitbox.collision_shape.shape as CircleShape2D).duplicate() as CircleShape2D
		circle.radius = radius
		hitbox.collision_shape.shape = circle
	queue_redraw()

func _process(delta: float) -> void:
	if _state == 0:
		_windup -= delta
		queue_redraw()
		if _windup <= 0.0:
			_state = 1
			hitbox.activate(self, 1, _damage, _force, _active_timer, _stun)
			queue_redraw()
	elif _state == 1:
		_active_timer -= delta
		if _active_timer <= 0.0:
			_state = 2
			_windup = 0.2
			queue_redraw()
	elif _state == 2:
		_windup -= delta
		if _windup <= 0.0:
			queue_free()

func _draw() -> void:
	if _state == 0:
		var progress = maxf(0.0, 1.0 - (_windup / _max_windup))
		draw_circle(Vector2(0, -4), radius, Color(1.0, 0.2, 0.2, 0.3))
		draw_arc(Vector2(0, -4), radius * progress, 0, TAU, 32, Color(1.0, 0.1, 0.1, 0.8), 2.0)
	elif _state == 1:
		var points = PackedVector2Array([Vector2(-radius*0.8, 0), Vector2(0, -radius*2.0), Vector2(radius*0.8, 0)])
		draw_colored_polygon(points, Color(0.6, 0.4, 0.3, 1.0))
		draw_line(Vector2(0, -radius*2.0), Vector2(0, 0), Color(0.4, 0.2, 0.1, 1.0), 3.0)
	elif _state == 2:
		var alpha = maxf(0.0, _windup / 0.2)
		var points = PackedVector2Array([Vector2(-radius*0.8, 0), Vector2(0, -radius*2.0), Vector2(radius*0.8, 0)])
		draw_colored_polygon(points, Color(0.6, 0.4, 0.3, alpha))
