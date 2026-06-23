class_name BirdEliteVisual
extends Node2D

@export var body_color: Color = Color(0.28, 0.42, 0.58, 1.0)
@export var wing_color: Color = Color(0.2, 0.31, 0.45, 1.0)
@export var accent_color: Color = Color(0.9, 0.7, 0.24, 1.0)

var pose: StringName = "idle"
var facing_dir: int = -1
var hurt_flash: float = 0.0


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


func _process(delta: float) -> void:
	hurt_flash = max(0.0, hurt_flash - delta)
	if hurt_flash <= 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var color := Color.WHITE if hurt_flash > 0.0 else body_color
	var wing := Color.WHITE if hurt_flash > 0.0 else wing_color
	var f := float(facing_dir)
	var body_center := Vector2(0.0, -44.0)
	var wing_lift := 0.0
	var body_tilt := 0.0
	var eye_color := Color(0.04, 0.06, 0.08, 1.0)

	match String(pose):
		"walk":
			body_tilt = 3.0 * f
		"fan_windup":
			body_tilt = -6.0 * f
			wing_lift = -14.0
		"fan_attack":
			body_tilt = 8.0 * f
			wing_lift = 9.0
		"takeoff", "dive_windup":
			body_center.y -= 12.0
			wing_lift = -24.0
		"dive":
			body_center.y -= 4.0
			body_tilt = 13.0 * f
			wing_lift = -7.0
		"recover":
			body_center.y += 5.0
		"hurt":
			body_tilt = -7.0 * f
		"dead":
			_draw_dead(color, wing)
			return

	draw_colored_polygon(_ellipse_points(Vector2(0.0, -12.0), Vector2(42.0, 10.0), 28), Color(0.04, 0.07, 0.08, 0.28))

	var left_wing := PackedVector2Array([
		body_center + Vector2(-8.0, -3.0),
		body_center + Vector2(-76.0 * f, -28.0 + wing_lift),
		body_center + Vector2(-45.0 * f, 12.0 + wing_lift * 0.35),
	])
	var right_wing := PackedVector2Array([
		body_center + Vector2(4.0, -2.0),
		body_center + Vector2(54.0 * f, -25.0 + wing_lift),
		body_center + Vector2(38.0 * f, 15.0 + wing_lift * 0.3),
	])
	draw_colored_polygon(left_wing, wing.darkened(0.04))
	draw_colored_polygon(right_wing, wing.lightened(0.05))

	draw_colored_polygon(_ellipse_points(body_center + Vector2(body_tilt, 0.0), Vector2(32.0, 23.0), 32), color)
	draw_colored_polygon(_ellipse_points(body_center + Vector2(23.0 * f + body_tilt, -11.0), Vector2(17.0, 15.0), 24), color.lightened(0.08))

	draw_colored_polygon(PackedVector2Array([
		body_center + Vector2(37.0 * f + body_tilt, -11.0),
		body_center + Vector2(58.0 * f + body_tilt, -6.0),
		body_center + Vector2(37.0 * f + body_tilt, 1.0),
	]), accent_color)

	draw_circle(body_center + Vector2(28.0 * f + body_tilt, -16.0), 3.0, eye_color)
	draw_colored_polygon(PackedVector2Array([
		body_center + Vector2(-28.0 * f + body_tilt, 8.0),
		body_center + Vector2(-70.0 * f + body_tilt, -6.0),
		body_center + Vector2(-51.0 * f + body_tilt, 17.0),
	]), color.darkened(0.12))

	draw_line(body_center + Vector2(-10.0, 21.0), body_center + Vector2(-16.0, 42.0), accent_color.darkened(0.18), 4.0)
	draw_line(body_center + Vector2(8.0, 21.0), body_center + Vector2(15.0, 42.0), accent_color.darkened(0.18), 4.0)


func _draw_dead(color: Color, wing: Color) -> void:
	draw_colored_polygon(_ellipse_points(Vector2(0.0, -20.0), Vector2(50.0, 13.0), 28), wing.darkened(0.18))
	draw_colored_polygon(_ellipse_points(Vector2(14.0 * facing_dir, -29.0), Vector2(34.0, 17.0), 28), color.darkened(0.22))
	draw_line(Vector2(29.0 * facing_dir, -35.0), Vector2(48.0 * facing_dir, -31.0), accent_color.darkened(0.15), 4.0)


func _ellipse_points(center: Vector2, radius: Vector2, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments):
		var angle := TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points
