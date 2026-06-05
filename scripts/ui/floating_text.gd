class_name FloatingText
extends Node2D

@onready var label: Label = $Label

var _text: String = ""
var _color: Color = Color.WHITE
var _duration: float = 0.9


func setup(text: String, color: Color, duration: float = 0.9) -> void:
	_text = text
	_color = color
	_duration = duration
	if is_node_ready():
		_apply()


func _ready() -> void:
	_apply()
	var tween := create_tween()
	tween.tween_interval(_duration)
	tween.tween_property(self, "modulate:a", 0.0, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.finished.connect(queue_free)


func _apply() -> void:
	label.text = _text
	label.modulate = _color
