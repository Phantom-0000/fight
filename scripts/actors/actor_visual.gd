class_name ActorVisual
extends Node2D

@export var body_color: Color = Color(0.2, 0.55, 1.0, 1.0)
@export var accent_color: Color = Color(1.0, 0.82, 0.25, 1.0)
@export var is_enemy: bool = false
@export var creature_style: String = "humanoid"

var pose: StringName = "idle"
var facing_dir: int = 1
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
	var eye_color := Color(0.08, 0.1, 0.12, 1.0)
	if is_enemy and creature_style != "humanoid":
		_draw_animal(color, eye_color)
		return

	var foot_y := 0.0
	var lean := 0.0
	var body_offset := Vector2.ZERO

	if pose == "run":
		lean = 3.0 * facing_dir
	elif pose == "dodge":
		lean = 8.0 * facing_dir
		body_offset.y = 2.0
	elif pose == "cast":
		draw_arc(Vector2(0.0, -28.0), 28.0, 0.0, TAU, 32, accent_color.lightened(0.15), 3.0)
	elif pose == "hurt":
		body_offset.x = -4.0 * facing_dir
	elif pose == "dead":
		draw_rect(Rect2(-21.0, -16.0, 42.0, 14.0), color.darkened(0.25), true)
		draw_circle(Vector2(18.0 * facing_dir, -20.0), 8.0, color.darkened(0.1))
		draw_line(Vector2(-8.0, -6.0), Vector2(-24.0, -6.0), accent_color, 3.0)
		return

	var torso := Rect2(Vector2(-13.0 + lean, -42.0) + body_offset, Vector2(26.0, 36.0))
	draw_rect(torso, color, true)
	draw_circle(Vector2(lean + body_offset.x, -53.0), 10.0, color.lightened(0.1))
	draw_circle(Vector2(lean + body_offset.x + 4.0 * facing_dir, -55.0), 2.0, eye_color)

	var arm_start := Vector2(lean + 8.0 * facing_dir, -31.0) + body_offset
	var arm_end := Vector2(lean + 19.0 * facing_dir, -25.0) + body_offset
	draw_line(arm_start, arm_end, accent_color, 4.0)
	draw_line(Vector2(-8.0, -6.0), Vector2(-13.0, foot_y), color.darkened(0.15), 4.0)
	draw_line(Vector2(8.0, -6.0), Vector2(14.0, foot_y), color.darkened(0.15), 4.0)

	if pose == "dodge":
		var trail_color := accent_color.lightened(0.2)
		draw_line(Vector2(-18.0 * facing_dir, -38.0), Vector2(-52.0 * facing_dir, -38.0), trail_color, 3.0)
		draw_line(Vector2(-14.0 * facing_dir, -26.0), Vector2(-42.0 * facing_dir, -24.0), trail_color.darkened(0.08), 2.0)

	if pose == "attack" or pose == "skill":
		var reach := 54.0 if pose == "attack" else 88.0
		var width := 5.0 if pose == "attack" else 8.0
		var blade_color := accent_color.lightened(0.22) if pose == "skill" else accent_color
		draw_line(Vector2(14.0 * facing_dir, -30.0), Vector2(reach * facing_dir, -24.0), blade_color, width)
		if pose == "skill":
			draw_circle(Vector2(60.0 * facing_dir, -25.0), 11.0, Color(0.55, 0.9, 1.0, 0.35))


func _draw_animal(color: Color, eye_color: Color) -> void:
	var lean := 0.0
	var body_offset := Vector2.ZERO
	if pose == "run":
		lean = 3.0 * facing_dir
	elif pose == "hurt":
		body_offset.x = -5.0 * facing_dir
	elif pose == "cast":
		draw_arc(Vector2(0.0, -28.0), 35.0, 0.0, TAU, 36, accent_color.lightened(0.2), 3.0)
		draw_arc(Vector2(0.0, -28.0), 50.0, 0.0, TAU, 44, Color(accent_color.r, accent_color.g, accent_color.b, 0.35), 2.0)

	if pose == "dead":
		_draw_animal_dead(color)
		return

	match creature_style:
		"fox":
			_draw_fox(color, eye_color, lean, body_offset)
		"boar":
			_draw_boar(color, eye_color, lean, body_offset)
		"lizard":
			_draw_lizard(color, eye_color, lean, body_offset)
		_:
			_draw_fox(color, eye_color, lean, body_offset)

	if pose == "attack":
		_draw_animal_attack_effect()


func _draw_fox(color: Color, eye_color: Color, lean: float, body_offset: Vector2) -> void:
	var f := float(facing_dir)
	var base := body_offset + Vector2(lean, 0.0)
	_draw_ellipse(Vector2(-6.0, -26.0) + base, Vector2(29.0, 15.0), color)
	_draw_ellipse(Vector2(23.0 * f, -39.0) + base, Vector2(13.0, 11.0), color.lightened(0.08))
	draw_colored_polygon(PackedVector2Array([
		Vector2(14.0 * f, -49.0) + base,
		Vector2(20.0 * f, -65.0) + base,
		Vector2(26.0 * f, -48.0) + base,
	]), color.darkened(0.04))
	draw_colored_polygon(PackedVector2Array([
		Vector2(25.0 * f, -48.0) + base,
		Vector2(34.0 * f, -61.0) + base,
		Vector2(35.0 * f, -43.0) + base,
	]), color.darkened(0.04))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-31.0 * f, -28.0) + base,
		Vector2(-56.0 * f, -42.0) + base,
		Vector2(-45.0 * f, -21.0) + base,
	]), color.lightened(0.12))
	draw_line(Vector2(-13.0, -14.0) + base, Vector2(-18.0, 0.0) + base, color.darkened(0.2), 4.0)
	draw_line(Vector2(7.0, -14.0) + base, Vector2(12.0, 0.0) + base, color.darkened(0.2), 4.0)
	draw_circle(Vector2(27.0 * f, -41.0) + base, 2.2, eye_color)
	draw_line(Vector2(33.0 * f, -36.0) + base, Vector2(43.0 * f, -34.0) + base, accent_color, 3.0)


func _draw_boar(color: Color, eye_color: Color, lean: float, body_offset: Vector2) -> void:
	var f := float(facing_dir)
	var base := body_offset + Vector2(lean, 0.0)
	_draw_ellipse(Vector2(-6.0, -28.0) + base, Vector2(38.0, 21.0), color)
	_draw_ellipse(Vector2(27.0 * f, -31.0) + base, Vector2(18.0, 16.0), color.lightened(0.05))
	_draw_ellipse(Vector2(41.0 * f, -30.0) + base, Vector2(10.0, 8.0), color.darkened(0.12))
	draw_circle(Vector2(44.0 * f, -32.0) + base, 1.6, eye_color)
	draw_circle(Vector2(44.0 * f, -27.0) + base, 1.6, eye_color)
	draw_circle(Vector2(30.0 * f, -39.0) + base, 2.5, eye_color)
	draw_line(Vector2(37.0 * f, -22.0) + base, Vector2(52.0 * f, -15.0) + base, Color(0.95, 0.92, 0.72, 1.0), 3.0)
	draw_line(Vector2(36.0 * f, -26.0) + base, Vector2(52.0 * f, -31.0) + base, Color(0.95, 0.92, 0.72, 1.0), 3.0)
	for index in range(4):
		var x := -18.0 + float(index) * 12.0
		draw_line(Vector2(x, -48.0) + base, Vector2(x + 5.0 * f, -58.0) + base, accent_color.darkened(0.15), 3.0)
	draw_line(Vector2(-22.0, -10.0) + base, Vector2(-27.0, 0.0) + base, color.darkened(0.25), 5.0)
	draw_line(Vector2(13.0, -10.0) + base, Vector2(18.0, 0.0) + base, color.darkened(0.25), 5.0)


func _draw_lizard(color: Color, eye_color: Color, lean: float, body_offset: Vector2) -> void:
	var f := float(facing_dir)
	var base := body_offset + Vector2(lean, 0.0)
	_draw_ellipse(Vector2(-7.0, -24.0) + base, Vector2(36.0, 14.0), color)
	_draw_ellipse(Vector2(27.0 * f, -31.0) + base, Vector2(15.0, 10.0), color.lightened(0.08))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-36.0 * f, -25.0) + base,
		Vector2(-67.0 * f, -31.0) + base,
		Vector2(-47.0 * f, -17.0) + base,
	]), color.darkened(0.1))
	for index in range(4):
		var x := -18.0 + float(index) * 12.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, -38.0) + base,
			Vector2(x + 4.0 * f, -51.0) + base,
			Vector2(x + 9.0, -36.0) + base,
		]), accent_color.darkened(0.1))
	draw_line(Vector2(-20.0, -15.0) + base, Vector2(-30.0, -3.0) + base, color.darkened(0.18), 4.0)
	draw_line(Vector2(8.0, -14.0) + base, Vector2(18.0, -2.0) + base, color.darkened(0.18), 4.0)
	draw_circle(Vector2(31.0 * f, -34.0) + base, 2.4, eye_color)
	draw_line(Vector2(34.0 * f, -27.0) + base, Vector2(47.0 * f, -25.0) + base, accent_color, 3.0)


func _draw_animal_attack_effect() -> void:
	var f := float(facing_dir)
	var front := Vector2(44.0 * f, -28.0)
	match creature_style:
		"fox":
			_draw_front_arc(front, 20.0, 0.78, accent_color.lightened(0.2), 4.0)
			_draw_front_arc(front + Vector2(6.0 * f, 7.0), 14.0, 0.65, Color(1.0, 0.92, 0.55, 0.82), 3.0)
			draw_line(Vector2(30.0 * f, -23.0), Vector2(65.0 * f, -15.0), Color(1.0, 0.72, 0.36, 0.55), 2.0)
		"boar":
			draw_line(Vector2(34.0 * f, -35.0), Vector2(72.0 * f, -38.0), accent_color.lightened(0.15), 5.0)
			draw_line(Vector2(36.0 * f, -25.0), Vector2(74.0 * f, -21.0), Color(0.95, 0.92, 0.72, 0.8), 4.0)
			draw_circle(Vector2(63.0 * f, -29.0), 12.0, Color(1.0, 0.86, 0.38, 0.22))
		"lizard":
			_draw_front_arc(front + Vector2(5.0 * f, 1.0), 24.0, 0.55, accent_color.lightened(0.25), 5.0)
			draw_line(Vector2(24.0 * f, -23.0), Vector2(68.0 * f, -17.0), Color(0.6, 1.0, 0.74, 0.45), 3.0)
			draw_circle(Vector2(50.0 * f, -26.0), 9.0, Color(0.4, 1.0, 0.62, 0.25))
		_:
			_draw_front_arc(front, 20.0, 0.78, accent_color, 4.0)


func _draw_animal_dead(color: Color) -> void:
	match creature_style:
		"boar":
			_draw_ellipse(Vector2(0.0, -18.0), Vector2(43.0, 14.0), color.darkened(0.22))
			draw_line(Vector2(29.0 * facing_dir, -16.0), Vector2(52.0 * facing_dir, -12.0), Color(0.95, 0.92, 0.72, 1.0), 3.0)
		"lizard":
			_draw_ellipse(Vector2(0.0, -15.0), Vector2(42.0, 10.0), color.darkened(0.22))
			draw_line(Vector2(-25.0 * facing_dir, -15.0), Vector2(-63.0 * facing_dir, -8.0), color.darkened(0.28), 5.0)
		_:
			_draw_ellipse(Vector2(0.0, -16.0), Vector2(34.0, 12.0), color.darkened(0.2))
			draw_colored_polygon(PackedVector2Array([
				Vector2(-25.0 * facing_dir, -17.0),
				Vector2(-55.0 * facing_dir, -21.0),
				Vector2(-38.0 * facing_dir, -8.0),
			]), color.darkened(0.05))


func _draw_front_arc(center: Vector2, radius: float, spread: float, color: Color, width: float) -> void:
	var base_angle := 0.0 if facing_dir > 0 else PI
	draw_arc(center, radius, base_angle - spread, base_angle + spread, 18, color, width)


func _draw_ellipse(center: Vector2, radius: Vector2, color: Color, segments: int = 32) -> void:
	draw_colored_polygon(_ellipse_points(center, radius, segments), color)


func _ellipse_points(center: Vector2, radius: Vector2, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(segments):
		var angle := TAU * float(index) / float(segments)
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points
