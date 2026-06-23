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
	var pose_name := String(pose)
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
	elif pose_name.begins_with("attack_windup"):
		lean = -4.0 * facing_dir
	elif pose_name.begins_with("attack"):
		lean = 2.5 * facing_dir if pose_name != "attack_3" else 5.0 * facing_dir
	elif pose_name.begins_with("greatsword"):
		if pose_name == "greatsword_charge":
			lean = -5.0 * facing_dir
		else:
			lean = 7.0 * facing_dir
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

	if pose_name.begins_with("greatsword"):
		_draw_greatsword_effect(pose_name)
	elif pose_name.begins_with("attack_windup"):
		_draw_humanoid_windup_effect()
	elif pose_name.begins_with("attack") or pose == "skill":
		var reach := 88.0 if pose == "skill" else 54.0
		var width := 8.0 if pose == "skill" else 5.0
		var blade_color := accent_color.lightened(0.22) if pose == "skill" else accent_color
		if pose_name == "attack_1":
			reach = 48.0
			width = 4.0
			draw_line(Vector2(13.0 * facing_dir, -32.0), Vector2(reach * facing_dir, -24.0), blade_color, width)
			_draw_front_arc(Vector2(38.0 * facing_dir, -25.0), 13.0, 0.5, Color(1.0, 0.9, 0.42, 0.55), 2.0)
		elif pose_name == "attack_2":
			reach = 58.0
			width = 5.0
			draw_line(Vector2(11.0 * facing_dir, -23.0), Vector2(reach * facing_dir, -36.0), blade_color.lightened(0.08), width)
			_draw_front_arc(Vector2(42.0 * facing_dir, -30.0), 19.0, 0.68, Color(1.0, 0.86, 0.34, 0.62), 3.0)
		elif pose_name == "attack_3":
			reach = 66.0
			width = 7.0
			draw_line(Vector2(10.0 * facing_dir, -36.0), Vector2(reach * facing_dir, -18.0), blade_color.lightened(0.18), width)
			_draw_front_arc(Vector2(43.0 * facing_dir, -27.0), 28.0, 0.9, Color(1.0, 0.94, 0.44, 0.72), 5.0)
			draw_circle(Vector2(58.0 * facing_dir, -20.0), 8.0, Color(1.0, 0.76, 0.26, 0.24))
		else:
			draw_line(Vector2(14.0 * facing_dir, -30.0), Vector2(reach * facing_dir, -24.0), blade_color, width)
		if pose == "skill":
			draw_circle(Vector2(60.0 * facing_dir, -25.0), 11.0, Color(0.55, 0.9, 1.0, 0.35))


func _draw_greatsword_effect(pose_name: String) -> void:
	var f := float(facing_dir)
	var blade_color := accent_color.lightened(0.12)
	var glow_color := Color(1.0, 0.9, 0.42, 0.58)

	if pose_name == "greatsword_charge":
		draw_line(Vector2(-9.0 * f, -36.0), Vector2(-58.0 * f, -76.0), blade_color.darkened(0.12), 9.0)
		draw_line(Vector2(-9.0 * f, -36.0), Vector2(-58.0 * f, -76.0), blade_color.lightened(0.16), 4.0)
		draw_arc(Vector2(0.0, -29.0), 43.0, 0.0, TAU, 36, Color(0.95, 0.86, 0.38, 0.38), 3.0)
		draw_arc(Vector2(0.0, -29.0), 56.0, 0.0, TAU, 40, Color(0.95, 0.86, 0.38, 0.2), 2.0)
		return

	if pose_name == "greatsword_1":
		draw_line(Vector2(9.0 * f, -35.0), Vector2(77.0 * f, -18.0), blade_color, 9.0)
		draw_line(Vector2(14.0 * f, -34.0), Vector2(82.0 * f, -17.0), blade_color.lightened(0.18), 4.0)
		_draw_front_arc(Vector2(42.0 * f, -27.0), 48.0, 1.22, glow_color, 7.0)
		draw_circle(Vector2(72.0 * f, -18.0), 10.0, Color(1.0, 0.78, 0.25, 0.22))
	elif pose_name == "greatsword_2":
		draw_line(Vector2(5.0 * f, -49.0), Vector2(90.0 * f, -6.0), blade_color.lightened(0.08), 11.0)
		draw_line(Vector2(11.0 * f, -47.0), Vector2(96.0 * f, -5.0), blade_color.lightened(0.22), 5.0)
		_draw_front_arc(Vector2(40.0 * f, -29.0), 64.0, 1.42, Color(1.0, 0.86, 0.34, 0.68), 9.0)
		_draw_front_arc(Vector2(50.0 * f, -25.0), 42.0, 1.18, Color(1.0, 0.94, 0.52, 0.38), 5.0)
	else:
		draw_line(Vector2(6.0 * f, -48.0), Vector2(112.0 * f, -10.0), blade_color.lightened(0.18), 12.0)
		draw_line(Vector2(12.0 * f, -46.0), Vector2(118.0 * f, -9.0), Color(1.0, 0.96, 0.62, 0.9), 5.0)
		_draw_front_arc(Vector2(43.0 * f, -28.0), 82.0, 1.52, Color(1.0, 0.8, 0.26, 0.76), 10.0)
		_draw_front_arc(Vector2(49.0 * f, -24.0), 58.0, 1.24, Color(1.0, 0.98, 0.68, 0.42), 6.0)
		draw_circle(Vector2(96.0 * f, -13.0), 15.0, Color(1.0, 0.72, 0.22, 0.24))


func _draw_animal(color: Color, eye_color: Color) -> void:
	var pose_name := String(pose)
	var lean := 0.0
	var body_offset := Vector2.ZERO
	if pose == "run":
		lean = 3.0 * facing_dir
	elif pose == "hurt":
		body_offset.x = -5.0 * facing_dir
	elif pose_name.begins_with("attack_windup"):
		match creature_style:
			"fox":
				lean = -7.0 * facing_dir
				body_offset.y = 2.0
			"boar":
				lean = -9.0 * facing_dir
				body_offset.x = -5.0 * facing_dir
			"lizard":
				lean = -5.0 * facing_dir
				body_offset.y = -1.0
			_:
				lean = -5.0 * facing_dir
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
		"shell":
			_draw_shell_creature(color, eye_color, lean, body_offset)
		"hopper":
			_draw_hopper_creature(color, eye_color, lean, body_offset)
		"spore":
			_draw_spore_creature(color, eye_color, lean, body_offset)
		"crystal_shooter":
			_draw_crystal_shooter(color, eye_color, lean, body_offset)
		"crystal_hunter":
			_draw_crystal_hunter(color, eye_color, lean, body_offset)
		_:
			_draw_fox(color, eye_color, lean, body_offset)

	if pose_name.begins_with("attack_windup"):
		_draw_animal_windup_effect()
	elif pose == "attack":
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


func _draw_shell_creature(color: Color, eye_color: Color, lean: float, body_offset: Vector2) -> void:
	var f := float(facing_dir)
	var base := body_offset + Vector2(lean, 0.0)
	_draw_ellipse(Vector2(-4.0, -24.0) + base, Vector2(37.0, 16.0), color.darkened(0.08))
	_draw_ellipse(Vector2(-7.0, -31.0) + base, Vector2(31.0, 19.0), color.lightened(0.05))
	for index in range(4):
		var x := -28.0 + float(index) * 17.0
		draw_line(Vector2(x, -45.0) + base, Vector2(x + 10.0, -18.0) + base, accent_color.darkened(0.18), 3.0)
	_draw_ellipse(Vector2(28.0 * f, -27.0) + base, Vector2(13.0, 10.0), color.lightened(0.12))
	draw_circle(Vector2(33.0 * f, -31.0) + base, 2.2, eye_color)
	draw_line(Vector2(22.0 * f, -18.0) + base, Vector2(46.0 * f, -13.0) + base, accent_color, 4.0)
	draw_line(Vector2(-20.0, -11.0) + base, Vector2(-29.0, 0.0) + base, color.darkened(0.22), 5.0)
	draw_line(Vector2(10.0, -10.0) + base, Vector2(20.0, 0.0) + base, color.darkened(0.22), 5.0)


func _draw_hopper_creature(color: Color, eye_color: Color, lean: float, body_offset: Vector2) -> void:
	var f := float(facing_dir)
	var base := body_offset + Vector2(lean, 0.0)
	var crouch := 5.0 if String(pose).begins_with("attack_windup") else 0.0
	_draw_ellipse(Vector2(-7.0, -24.0 + crouch) + base, Vector2(27.0, 13.0), color)
	_draw_ellipse(Vector2(20.0 * f, -35.0 + crouch) + base, Vector2(13.0, 12.0), color.lightened(0.1))
	draw_circle(Vector2(24.0 * f, -38.0 + crouch) + base, 2.6, eye_color)
	draw_line(Vector2(13.0 * f, -44.0 + crouch) + base, Vector2(30.0 * f, -62.0 + crouch) + base, accent_color, 2.0)
	draw_line(Vector2(20.0 * f, -43.0 + crouch) + base, Vector2(41.0 * f, -58.0 + crouch) + base, accent_color, 2.0)
	draw_line(Vector2(-20.0, -15.0 + crouch) + base, Vector2(-42.0, -2.0) + base, color.darkened(0.22), 5.0)
	draw_line(Vector2(6.0, -14.0 + crouch) + base, Vector2(28.0, -1.0) + base, color.darkened(0.22), 5.0)
	draw_line(Vector2(-14.0, -22.0 + crouch) + base, Vector2(-34.0, -38.0 + crouch) + base, accent_color.darkened(0.12), 3.0)


func _draw_spore_creature(color: Color, eye_color: Color, lean: float, body_offset: Vector2) -> void:
	var f := float(facing_dir)
	var base := body_offset + Vector2(lean, 0.0)
	draw_rect(Rect2(Vector2(-12.0, -32.0) + base, Vector2(24.0, 32.0)), color.darkened(0.1), true)
	_draw_ellipse(Vector2(0.0, -45.0) + base, Vector2(32.0, 16.0), color)
	_draw_ellipse(Vector2(-15.0, -46.0) + base, Vector2(7.0, 5.0), accent_color.lightened(0.18))
	_draw_ellipse(Vector2(6.0, -53.0) + base, Vector2(6.0, 4.0), accent_color.lightened(0.12))
	_draw_ellipse(Vector2(18.0, -42.0) + base, Vector2(5.0, 4.0), accent_color.lightened(0.22))
	draw_circle(Vector2(5.0 * f, -29.0) + base, 2.0, eye_color)
	if pose == "cast":
		draw_arc(Vector2(0.0, -24.0) + base, 39.0, 0.0, TAU, 34, Color(0.56, 1.0, 0.46, 0.45), 3.0)
		draw_circle(Vector2(-24.0, -58.0) + base, 4.0, Color(0.68, 1.0, 0.42, 0.35))
		draw_circle(Vector2(28.0, -51.0) + base, 5.0, Color(0.68, 1.0, 0.42, 0.3))
	draw_line(Vector2(-8.0, -4.0) + base, Vector2(-18.0, 0.0) + base, color.darkened(0.22), 4.0)
	draw_line(Vector2(8.0, -4.0) + base, Vector2(18.0, 0.0) + base, color.darkened(0.22), 4.0)


func _draw_crystal_shooter(color: Color, eye_color: Color, lean: float, body_offset: Vector2) -> void:
	var f := float(facing_dir)
	var base := body_offset + Vector2(lean, 0.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-17.0, -10.0) + base,
		Vector2(-10.0, -43.0) + base,
		Vector2(12.0, -48.0) + base,
		Vector2(20.0, -15.0) + base,
		Vector2(6.0, 0.0) + base,
		Vector2(-8.0, 0.0) + base,
	]), color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(10.0 * f, -34.0) + base,
		Vector2(30.0 * f, -42.0) + base,
		Vector2(36.0 * f, -28.0) + base,
		Vector2(16.0 * f, -22.0) + base,
	]), accent_color.lightened(0.08))
	draw_circle(Vector2(12.0 * f, -33.0) + base, 2.4, eye_color)
	draw_line(Vector2(17.0 * f, -21.0) + base, Vector2(43.0 * f, -13.0) + base, accent_color, 3.0)
	if pose == "cast":
		draw_arc(Vector2(31.0 * f, -30.0) + base, 28.0, 0.0, TAU, 32, Color(0.58, 0.94, 1.0, 0.58), 3.0)
		draw_circle(Vector2(46.0 * f, -28.0) + base, 7.0, Color(0.72, 0.96, 1.0, 0.5))
	draw_line(Vector2(-10.0, -2.0) + base, Vector2(-20.0, 0.0) + base, color.darkened(0.22), 4.0)
	draw_line(Vector2(9.0, -2.0) + base, Vector2(19.0, 0.0) + base, color.darkened(0.22), 4.0)


func _draw_crystal_hunter(color: Color, eye_color: Color, lean: float, body_offset: Vector2) -> void:
	var f := float(facing_dir)
	var base := body_offset + Vector2(lean, 0.0)
	_draw_ellipse(Vector2(-6.0, -28.0) + base, Vector2(30.0, 17.0), color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-6.0, -48.0) + base,
		Vector2(15.0 * f, -65.0) + base,
		Vector2(25.0 * f, -42.0) + base,
		Vector2(5.0 * f, -32.0) + base,
	]), color.lightened(0.08))
	draw_circle(Vector2(10.0 * f, -46.0) + base, 2.6, eye_color)
	draw_line(Vector2(16.0 * f, -32.0) + base, Vector2(64.0 * f, -53.0) + base, accent_color.lightened(0.12), 6.0)
	draw_line(Vector2(18.0 * f, -22.0) + base, Vector2(68.0 * f, -4.0) + base, accent_color.darkened(0.04), 6.0)
	draw_line(Vector2(-20.0, -14.0) + base, Vector2(-30.0, 0.0) + base, color.darkened(0.24), 5.0)
	draw_line(Vector2(10.0, -14.0) + base, Vector2(22.0, 0.0) + base, color.darkened(0.24), 5.0)
	if pose == "guard":
		draw_colored_polygon(PackedVector2Array([
			Vector2(23.0 * f, -58.0) + base,
			Vector2(82.0 * f, -45.0) + base,
			Vector2(82.0 * f, -6.0) + base,
			Vector2(23.0 * f, -3.0) + base,
		]), Color(0.64, 0.92, 1.0, 0.24))
		draw_line(Vector2(34.0 * f, -52.0) + base, Vector2(34.0 * f, -6.0) + base, Color(0.86, 1.0, 1.0, 0.85), 4.0)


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
		"shell":
			draw_line(Vector2(28.0 * f, -25.0), Vector2(76.0 * f, -13.0), accent_color.lightened(0.1), 6.0)
			_draw_front_arc(front + Vector2(7.0 * f, 4.0), 26.0, 0.58, Color(0.95, 0.9, 0.58, 0.58), 4.0)
		"hopper":
			draw_line(Vector2(18.0 * f, -31.0), Vector2(68.0 * f, -20.0), accent_color.lightened(0.18), 4.0)
			draw_circle(Vector2(55.0 * f, -24.0), 10.0, Color(0.66, 1.0, 0.5, 0.22))
		"spore":
			draw_circle(Vector2(35.0 * f, -28.0), 20.0, Color(0.42, 1.0, 0.5, 0.22))
		"crystal_shooter":
			draw_circle(Vector2(48.0 * f, -28.0), 10.0, Color(0.6, 0.95, 1.0, 0.34))
			draw_line(Vector2(18.0 * f, -25.0), Vector2(64.0 * f, -21.0), accent_color.lightened(0.12), 3.0)
		"crystal_hunter":
			_draw_front_arc(front + Vector2(12.0 * f, 1.0), 48.0, 1.0, Color(0.6, 0.95, 1.0, 0.62), 7.0)
			draw_line(Vector2(18.0 * f, -34.0), Vector2(92.0 * f, -4.0), accent_color.lightened(0.18), 7.0)
		_:
			_draw_front_arc(front, 20.0, 0.78, accent_color, 4.0)


func _draw_animal_windup_effect() -> void:
	var f := float(facing_dir)
	var front := Vector2(43.0 * f, -28.0)
	match creature_style:
		"fox":
			draw_arc(front + Vector2(4.0 * f, -1.0), 30.0, -0.65 if facing_dir > 0 else PI - 0.65, 0.65 if facing_dir > 0 else PI + 0.65, 18, Color(1.0, 0.88, 0.28, 0.78), 3.0)
			draw_line(Vector2(18.0 * f, -18.0), Vector2(59.0 * f, -12.0), Color(1.0, 0.65, 0.24, 0.44), 2.0)
			draw_circle(Vector2(24.0 * f, -58.0), 4.0, Color(1.0, 0.88, 0.24, 0.85))
		"boar":
			draw_colored_polygon(PackedVector2Array([
				Vector2(28.0 * f, -44.0),
				Vector2(88.0 * f, -39.0),
				Vector2(88.0 * f, -16.0),
				Vector2(28.0 * f, -12.0),
			]), Color(1.0, 0.28, 0.16, 0.18))
			draw_line(Vector2(34.0 * f, -36.0), Vector2(76.0 * f, -36.0), Color(1.0, 0.32, 0.18, 0.72), 5.0)
			draw_line(Vector2(34.0 * f, -22.0), Vector2(78.0 * f, -20.0), Color(1.0, 0.82, 0.34, 0.58), 4.0)
			draw_circle(Vector2(-28.0 * f, -10.0), 5.0, Color(0.62, 0.48, 0.34, 0.4))
		"lizard":
			_draw_front_arc(front + Vector2(5.0 * f, 0.0), 35.0, 0.64, Color(0.42, 1.0, 0.62, 0.68), 4.0)
			_draw_front_arc(front + Vector2(7.0 * f, 1.0), 23.0, 0.48, Color(0.88, 1.0, 0.58, 0.48), 2.0)
			draw_circle(Vector2(42.0 * f, -28.0), 8.0, Color(0.42, 1.0, 0.62, 0.28))
			draw_line(Vector2(25.0 * f, -20.0), Vector2(63.0 * f, -15.0), Color(0.54, 1.0, 0.66, 0.38), 3.0)
		"shell":
			draw_colored_polygon(PackedVector2Array([
				Vector2(28.0 * f, -42.0),
				Vector2(92.0 * f, -34.0),
				Vector2(92.0 * f, -12.0),
				Vector2(28.0 * f, -10.0),
			]), Color(0.84, 0.94, 1.0, 0.16))
			draw_line(Vector2(30.0 * f, -24.0), Vector2(78.0 * f, -14.0), accent_color.lightened(0.12), 5.0)
		"hopper":
			draw_arc(Vector2(42.0 * f, -26.0), 32.0, -0.55 if facing_dir > 0 else PI - 0.55, 0.55 if facing_dir > 0 else PI + 0.55, 18, Color(0.68, 1.0, 0.38, 0.72), 3.0)
			draw_line(Vector2(-18.0 * f, -18.0), Vector2(-44.0 * f, -5.0), accent_color.darkened(0.08), 4.0)
		"spore":
			draw_arc(Vector2.ZERO + Vector2(0.0, -24.0), 46.0, 0.0, TAU, 38, Color(0.56, 1.0, 0.44, 0.58), 3.0)
			draw_circle(Vector2(0.0, -24.0), 10.0, Color(0.56, 1.0, 0.44, 0.24))
		"crystal_shooter":
			draw_arc(Vector2(44.0 * f, -29.0), 28.0, 0.0, TAU, 30, Color(0.64, 0.94, 1.0, 0.64), 3.0)
			draw_circle(Vector2(51.0 * f, -28.0), 6.0, Color(0.74, 1.0, 1.0, 0.42))
		"crystal_hunter":
			_draw_front_arc(front + Vector2(14.0 * f, 2.0), 68.0, 1.05, Color(0.58, 0.9, 1.0, 0.5), 5.0)
			_draw_front_arc(front + Vector2(4.0 * f, -1.0), 42.0, 0.78, Color(0.86, 1.0, 1.0, 0.34), 3.0)
			draw_line(Vector2(20.0 * f, -43.0), Vector2(92.0 * f, -57.0), Color(0.86, 1.0, 1.0, 0.78), 5.0)
			draw_circle(Vector2(58.0 * f, -48.0), 13.0, Color(0.5, 0.92, 1.0, 0.2))
			draw_circle(Vector2(78.0 * f, -52.0), 5.0, Color(0.9, 1.0, 1.0, 0.58))
		_:
			_draw_front_arc(front, 26.0, 0.7, Color(1.0, 0.86, 0.26, 0.68), 3.0)


func _draw_humanoid_windup_effect() -> void:
	var f := float(facing_dir)
	draw_arc(Vector2(35.0 * f, -28.0), 28.0, -0.7 if facing_dir > 0 else PI - 0.7, 0.7 if facing_dir > 0 else PI + 0.7, 18, Color(1.0, 0.86, 0.28, 0.72), 3.0)
	draw_line(Vector2(10.0 * f, -31.0), Vector2(45.0 * f, -25.0), Color(1.0, 0.72, 0.28, 0.45), 3.0)


func _draw_animal_dead(color: Color) -> void:
	match creature_style:
		"boar":
			_draw_ellipse(Vector2(0.0, -18.0), Vector2(43.0, 14.0), color.darkened(0.22))
			draw_line(Vector2(29.0 * facing_dir, -16.0), Vector2(52.0 * facing_dir, -12.0), Color(0.95, 0.92, 0.72, 1.0), 3.0)
		"lizard":
			_draw_ellipse(Vector2(0.0, -15.0), Vector2(42.0, 10.0), color.darkened(0.22))
			draw_line(Vector2(-25.0 * facing_dir, -15.0), Vector2(-63.0 * facing_dir, -8.0), color.darkened(0.28), 5.0)
		"shell":
			_draw_ellipse(Vector2(0.0, -17.0), Vector2(40.0, 12.0), color.darkened(0.24))
			draw_line(Vector2(-24.0, -20.0), Vector2(24.0, -12.0), accent_color.darkened(0.2), 4.0)
		"hopper":
			_draw_ellipse(Vector2(0.0, -15.0), Vector2(32.0, 10.0), color.darkened(0.24))
			draw_line(Vector2(-28.0, -10.0), Vector2(-48.0, -2.0), color.darkened(0.28), 4.0)
		"spore":
			draw_rect(Rect2(-15.0, -20.0, 30.0, 12.0), color.darkened(0.25), true)
			_draw_ellipse(Vector2(0.0, -28.0), Vector2(32.0, 10.0), color.darkened(0.18))
		"crystal_shooter":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-20.0, -14.0),
				Vector2(8.0, -28.0),
				Vector2(22.0, -11.0),
				Vector2(2.0, -4.0),
			]), color.darkened(0.22))
		"crystal_hunter":
			_draw_ellipse(Vector2(0.0, -16.0), Vector2(40.0, 12.0), color.darkened(0.24))
			draw_line(Vector2(20.0 * facing_dir, -22.0), Vector2(72.0 * facing_dir, -8.0), accent_color.darkened(0.08), 5.0)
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
