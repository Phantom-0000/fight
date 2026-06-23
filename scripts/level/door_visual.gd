class_name DoorVisual
extends Node2D

enum DoorType {
	NORMAL,
	HIDDEN,
	BOSS,
}

@export var door_type: DoorType = DoorType.NORMAL:
	set(value):
		door_type = value
		_apply_style()

@export var active: bool = true:
	set(value):
		active = value
		_apply_style()


func _ready() -> void:
	_apply_style()


func set_active(enabled: bool) -> void:
	active = enabled


func _apply_style() -> void:
	_set_polygon_color("OuterRing", _door_color("outer"))
	_set_polygon_color("InnerRing", _door_color("inner"))
	_set_polygon_color("Core", _door_color("core"))
	_set_polygon_color("Base", _door_color("base"))
	modulate = Color.WHITE if active else _inactive_modulate()


func _set_polygon_color(node_name: String, color: Color) -> void:
	var polygon := get_node_or_null(node_name) as Polygon2D
	if polygon == null:
		return
	polygon.color = color


func _door_color(part: String) -> Color:
	match door_type:
		DoorType.HIDDEN:
			match part:
				"outer":
					return Color(1.0, 0.72, 0.12, 0.32)
				"inner":
					return Color(1.0, 0.9, 0.32, 0.42)
				"core":
					return Color(1.0, 0.82, 0.18, 0.58)
				"base":
					return Color(0.24, 0.19, 0.08, 1.0)
		DoorType.BOSS:
			match part:
				"outer":
					return Color(1.0, 0.16, 0.1, 0.34)
				"inner":
					return Color(1.0, 0.46, 0.3, 0.44)
				"core":
					return Color(1.0, 0.18, 0.12, 0.62)
				"base":
					return Color(0.24, 0.08, 0.07, 1.0)
		_:
			match part:
				"outer":
					return Color(0.22, 0.85, 1.0, 0.28)
				"inner":
					return Color(0.72, 1.0, 0.92, 0.36)
				"core":
					return Color(0.85, 1.0, 0.78, 0.5)
				"base":
					return Color(0.15, 0.24, 0.26, 1.0)
	return Color.WHITE


func _inactive_modulate() -> Color:
	match door_type:
		DoorType.HIDDEN:
			return Color(0.64, 0.52, 0.22, 0.48)
		DoorType.BOSS:
			return Color(0.58, 0.34, 0.32, 0.48)
		_:
			return Color(0.44, 0.52, 0.56, 0.48)
