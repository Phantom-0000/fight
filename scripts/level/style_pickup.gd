extends Area2D

signal picked_up(style_id: String, style_name: String, newly_unlocked: bool)

@export var style_id: String = "greatsword"
@export var pickup_id: String = ""

var _time: float = 0.0
var _visual_offset_y: float = 0.0


func _ready() -> void:
	if PlayerProgress.has_style(style_id) or PlayerProgress.is_pickup_claimed(pickup_id):
		queue_free()
		return
	body_entered.connect(_on_body_entered)
	call_deferred("_pickup_existing_bodies")


func _process(delta: float) -> void:
	_time += delta
	_visual_offset_y = sin(_time * 2.8) * 4.0
	queue_redraw()


func _draw() -> void:
	var center := Vector2(0.0, _visual_offset_y)
	draw_circle(center, 23.0, Color(1.0, 0.82, 0.28, 0.28))
	draw_line(center + Vector2(-20.0, 18.0), center + Vector2(22.0, -24.0), Color(0.82, 0.92, 1.0, 1.0), 9.0)
	draw_line(center + Vector2(-18.0, 16.0), center + Vector2(18.0, -20.0), Color(1.0, 0.95, 0.58, 1.0), 4.0)
	draw_line(center + Vector2(-25.0, 10.0), center + Vector2(-9.0, 26.0), Color(0.42, 0.27, 0.14, 1.0), 5.0)
	draw_line(center + Vector2(-15.0, 8.0), center + Vector2(-4.0, -3.0), Color(0.48, 0.3, 0.14, 1.0), 8.0)
	draw_circle(center + Vector2(21.0, -23.0), 5.0, Color(1.0, 0.9, 0.36, 0.9))


func _pickup_existing_bodies() -> void:
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	var newly_unlocked := PlayerProgress.unlock_style(style_id)
	PlayerProgress.claim_pickup(pickup_id)
	PlayerProgress.set_selected_style(style_id)
	SoundManager.play_reward()
	picked_up.emit(style_id, PlayerProgress.get_style_display_name(style_id), newly_unlocked)
	queue_free()
