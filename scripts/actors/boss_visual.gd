class_name BossVisual
extends Node2D

@export var body_color: Color = Color(0.28, 0.68, 0.34, 1.0)
@export var belly_color: Color = Color(0.72, 0.86, 0.45, 1.0)
@export var accent_color: Color = Color(0.18, 0.36, 0.2, 1.0)

var pose: StringName = "idle"
var facing_dir: int = -1
var hurt_flash: float = 0.0
var enraged: bool = false
var smash_indicator_radius: float = 112.0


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


func set_smash_indicator_radius(radius: float) -> void:
	smash_indicator_radius = maxf(1.0, radius)
	queue_redraw()


func _process(delta: float) -> void:
	hurt_flash = max(0.0, hurt_flash - delta)
	if hurt_flash <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var color := Color.WHITE if hurt_flash > 0.0 else body_color
	if enraged and hurt_flash <= 0.0:
		color = body_color.lerp(Color(0.78, 0.24, 0.18, 1.0), 0.28)
	var body_center := Vector2(0.0, -42.0)
	var body_radius := Vector2(64.0, 43.0)
	var belly_center := Vector2(8.0 * facing_dir, -34.0)
	var belly_radius := Vector2(35.0, 25.0)
	var eye_y := -78.0

	if pose == "smash_windup":
		body_center.y = -34.0
		body_radius = Vector2(72.0, 33.0)
		belly_center.y = -29.0
		belly_radius = Vector2(40.0, 20.0)
		eye_y = -67.0
	elif pose == "spit_charge" or pose == "spit_windup":
		body_center.y = -39.0
		body_radius = Vector2(69.0, 39.0)
		belly_center.y = -32.0
		belly_radius = Vector2(38.0, 23.0)
		eye_y = -76.0
	elif pose == "leap" or pose == "smash_fall":
		body_center.y = -57.0
		body_radius = Vector2(54.0, 48.0)
		belly_center.y = -48.0
		eye_y = -95.0
	elif pose == "dead":
		draw_colored_polygon(_ellipse_points(Vector2(0.0, -20.0), Vector2(74.0, 18.0), 32), color.darkened(0.25))
		draw_line(Vector2(-26.0, -31.0), Vector2(28.0, -31.0), accent_color, 4.0)
		return

	if pose == "smash_fall":
		_draw_smash_indicator(Color(1.0, 0.86, 0.24, 0.12), Color(1.0, 0.86, 0.24, 0.72), 4.0)

	draw_colored_polygon(_ellipse_points(Vector2(-45.0, -13.0), Vector2(33.0, 16.0), 24), color.darkened(0.16))
	draw_colored_polygon(_ellipse_points(Vector2(45.0, -13.0), Vector2(33.0, 16.0), 24), color.darkened(0.16))
	draw_colored_polygon(_ellipse_points(body_center, body_radius, 40), color)
	draw_colored_polygon(_ellipse_points(belly_center, belly_radius, 32), belly_color)

	draw_circle(Vector2(-30.0, eye_y), 15.0, color.lightened(0.12))
	draw_circle(Vector2(30.0, eye_y), 15.0, color.lightened(0.12))
	var pupil_color := Color(0.58, 0.05, 0.04, 1.0) if enraged else Color(0.04, 0.06, 0.04, 1.0)
	draw_circle(Vector2(-30.0 + 4.0 * facing_dir, eye_y - 1.0), 5.0, pupil_color)
	draw_circle(Vector2(30.0 + 4.0 * facing_dir, eye_y - 1.0), 5.0, pupil_color)
	if enraged:
		draw_line(Vector2(-44.0, eye_y - 16.0), Vector2(-20.0, eye_y - 8.0), Color(0.06, 0.08, 0.04, 1.0), 4.0)
		draw_line(Vector2(44.0, eye_y - 16.0), Vector2(20.0, eye_y - 8.0), Color(0.06, 0.08, 0.04, 1.0), 4.0)
		draw_line(Vector2(-12.0, eye_y + 18.0), Vector2(12.0, eye_y + 18.0), Color(0.06, 0.08, 0.04, 0.8), 3.0)

	var mouth_y := -49.0
	var mouth_end := 24.0
	if pose == "spit_charge" or pose == "spit_windup":
		var charge_center := Vector2(34.0 * facing_dir, mouth_y)
		draw_circle(charge_center, 15.0, Color(0.72, 1.0, 0.36, 0.2))
		draw_arc(charge_center, 16.0, 0.0, TAU, 28, Color(0.82, 1.0, 0.42, 0.62), 3.0)
		draw_circle(charge_center, 6.0, Color(0.92, 1.0, 0.55, 0.8))
		draw_circle(charge_center - Vector2(9.0 * facing_dir, 0.0), 5.0, Color(0.05, 0.1, 0.06, 1.0))
	elif pose == "spit":
		draw_circle(Vector2(34.0 * facing_dir, mouth_y), 11.0, Color(0.05, 0.1, 0.06, 1.0))
	elif enraged:
		draw_line(Vector2(-mouth_end, mouth_y + 5.0), Vector2(0.0, mouth_y - 1.0), accent_color.darkened(0.15), 4.0)
		draw_line(Vector2(0.0, mouth_y - 1.0), Vector2(mouth_end, mouth_y + 5.0), accent_color.darkened(0.15), 4.0)
	else:
		draw_line(Vector2(-mouth_end, mouth_y), Vector2(mouth_end, mouth_y + 4.0), accent_color, 4.0)

	draw_circle(Vector2(-42.0, -43.0), 5.0, color.darkened(0.18))
	draw_circle(Vector2(42.0, -36.0), 4.5, color.darkened(0.18))
	draw_circle(Vector2(5.0, -62.0), 4.0, color.darkened(0.16))


func _draw_smash_indicator(fill_color: Color, ring_color: Color, width: float) -> void:
	var center := Vector2(0.0, -16.0)
	draw_circle(center, smash_indicator_radius, fill_color)
	draw_arc(center, smash_indicator_radius, 0.0, TAU, 96, ring_color, width)


func _ellipse_points(center: Vector2, radius: Vector2, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments):
		var angle := TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points
