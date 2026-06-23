class_name BossMoleVisual
extends Node2D

@export var body_color: Color = Color(0.48, 0.32, 0.22, 1.0)
@export var belly_color: Color = Color(0.68, 0.52, 0.40, 1.0)
@export var accent_color: Color = Color(0.28, 0.18, 0.12, 1.0)
@export var enraged_color: Color = Color(0.68, 0.22, 0.18, 1.0)

var pose: StringName = "idle"
var facing_dir: int = -1
var hurt_flash: float = 0.0
var enraged: bool = false
var burrowed: bool = false

func _ready() -> void:
	set_process(false)

func set_pose(new_pose: StringName, new_facing_dir: int) -> void:
	pose = new_pose
	facing_dir = -1 if new_facing_dir < 0 else 1
	queue_redraw()

func flash_hit() -> void:
	hurt_flash = 0.14
	set_process(true)
	queue_redraw()

func set_enraged(enabled: bool) -> void:
	enraged = enabled
	queue_redraw()

func set_burrowed(enabled: bool) -> void:
	burrowed = enabled
	queue_redraw()

func _process(delta: float) -> void:
	hurt_flash = max(0.0, hurt_flash - delta)
	if hurt_flash <= 0.0:
		set_process(false)
	queue_redraw()

func _draw() -> void:
	if burrowed:
		draw_colored_polygon(_ellipse_points(Vector2(0, 0), Vector2(38, 10), 16), accent_color.darkened(0.2))
		return

	var color := Color.WHITE if hurt_flash > 0.0 else body_color
	if enraged and hurt_flash <= 0.0:
		color = body_color.lerp(enraged_color, 0.4)

	var body_center := Vector2(0.0, -40.0)
	var body_radius := Vector2(50.0, 60.0)
	var belly_center := Vector2(5.0 * facing_dir, -35.0)
	var belly_radius := Vector2(31.0, 40.0)
	var eye_y := -72.0

	if pose == "dead":
		draw_colored_polygon(_ellipse_points(Vector2(0.0, -19.0), Vector2(56.0, 19.0), 32), color.darkened(0.25))
		return
	elif pose == "burrow_windup":
		body_center.y = -20.0
		body_radius = Vector2(50.0, 30.0)
		belly_center.y = -18.0
		belly_radius = Vector2(31.0, 20.0)
		eye_y = -38.0
	elif pose == "sweep_windup":
		body_radius = Vector2(60.0, 50.0)
		var sweep_rect = Rect2(Vector2(0, -94) if facing_dir == 1 else Vector2(-175, -94), Vector2(175, 112))
		draw_rect(sweep_rect, Color(1.0, 0.2, 0.2, 0.3))
		draw_rect(sweep_rect, Color(1.0, 0.1, 0.1, 0.8), false, 2.0)
	elif pose == "sweep_active":
		body_radius = Vector2(70.0, 40.0)
		body_center.y = -30.0
		belly_radius = Vector2(38.0, 30.0)
		belly_center.y = -25.0
		eye_y = -55.0
		var sweep_color := Color(1.0, 0.9, 0.2, 0.8)
		var start_ang = -PI/2 if facing_dir == 1 else PI/2
		var end_ang = PI/2 if facing_dir == 1 else PI*1.5
		draw_arc(Vector2(25.0 * facing_dir, -38.0), 88.0, start_ang, end_ang, 16, sweep_color, 10.0)
	elif pose == "spike_cast":
		body_radius = Vector2(45.0, 70.0)
		body_center.y = -50.0
		belly_radius = Vector2(28.0, 50.0)
		belly_center.y = -45.0
		eye_y = -88.0
	elif pose == "shoot":
		body_radius = Vector2(50.0, 60.0)
		belly_radius = Vector2(31.0, 40.0)
		body_center.y = -45.0
		belly_center.y = -40.0
		eye_y = -78.0

	draw_colored_polygon(_ellipse_points(body_center, body_radius, 40), color)
	draw_colored_polygon(_ellipse_points(belly_center, belly_radius, 32), belly_color)
	
	var snout_x = 44.0 * facing_dir
	var snout_y = -52.0
	draw_circle(Vector2(snout_x, snout_y), 10.0, Color(0.9, 0.4, 0.4, 1.0))
	
	var eye_offset_x = 15.0
	draw_circle(Vector2(-eye_offset_x, eye_y), 7.5, Color.WHITE)
	draw_circle(Vector2(eye_offset_x, eye_y), 7.5, Color.WHITE)
	var pupil_color := Color(0.8, 0.1, 0.1, 1.0) if enraged else Color(0.1, 0.1, 0.1, 1.0)
	draw_circle(Vector2(-eye_offset_x + 2.5 * facing_dir, eye_y), 3.8, pupil_color)
	draw_circle(Vector2(eye_offset_x + 2.5 * facing_dir, eye_y), 3.8, pupil_color)
	
	if enraged:
		draw_line(Vector2(-eye_offset_x - 10.0, eye_y - 7.5), Vector2(-eye_offset_x + 2.5, eye_y - 3.8), Color.BLACK, 3.8)
		draw_line(Vector2(eye_offset_x + 10.0, eye_y - 7.5), Vector2(eye_offset_x - 2.5, eye_y - 3.8), Color.BLACK, 3.8)

func _ellipse_points(center: Vector2, radius: Vector2, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments):
		var angle := TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points
