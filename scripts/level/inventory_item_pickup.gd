extends Area2D

signal picked_up(item_id: String, count: int, item_name: String)
signal pickup_failed(message: String)

@export var item_id: String = "magic_flask_upgrade"
@export var count: int = 1
@export var pickup_id: String = ""

var _time: float = 0.0
var _visual_offset_y: float = 0.0


func _ready() -> void:
	if PlayerProgress.is_pickup_claimed(pickup_id):
		queue_free()
		return
	body_entered.connect(_on_body_entered)
	call_deferred("_pickup_existing_bodies")


func _process(delta: float) -> void:
	_time += delta
	_visual_offset_y = sin(_time * 3.0) * 4.0
	queue_redraw()


func _draw() -> void:
	var colors := _get_item_colors()
	var aura_color := colors[0]
	var bottle_color := colors[1]
	var cap_color := colors[2]
	var center := Vector2(0.0, _visual_offset_y)
	draw_circle(center, 15.0, aura_color)
	draw_rect(Rect2(center + Vector2(-7.0, -10.0), Vector2(14.0, 20.0)), bottle_color, true)
	draw_rect(Rect2(center + Vector2(-5.0, -15.0), Vector2(10.0, 5.0)), cap_color, true)
	draw_line(center + Vector2(-4.0, 1.0), center + Vector2(4.0, 1.0), Color(0.92, 1.0, 1.0, 1.0), 2.0)
	draw_line(center + Vector2(0.0, -3.0), center + Vector2(0.0, 5.0), Color(0.92, 1.0, 1.0, 1.0), 2.0)


func _get_item_colors() -> Array[Color]:
	match item_id:
		PlayerProgress.ITEM_HP_DRAUGHT, PlayerProgress.LEGACY_ITEM_HP_DRAUGHT:
			return [
				Color(0.25, 1.0, 0.48, 0.32),
				Color(0.24, 0.78, 0.38, 0.9),
				Color(0.86, 1.0, 0.74, 0.95),
			]
		_:
			return [
				Color(0.25, 0.55, 1.0, 0.35),
				Color(0.25, 0.55, 1.0, 0.88),
				Color(0.82, 0.95, 1.0, 0.95),
			]


func _pickup_existing_bodies() -> void:
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if PlayerProgress.is_flask_upgrade_item(item_id):
		if PlayerProgress.add_flask_capacity(item_id, count):
			PlayerProgress.claim_pickup(pickup_id)
			SoundManager.play_reward()
			picked_up.emit(item_id, count, PlayerProgress.get_item_display_name(item_id))
			queue_free()
		else:
			pickup_failed.emit("Cannot upgrade this flask")
		return
	if PlayerProgress.add_item(item_id, count):
		PlayerProgress.claim_pickup(pickup_id)
		SoundManager.play_reward()
		picked_up.emit(item_id, count, PlayerProgress.get_item_display_name(item_id))
		queue_free()
	else:
		pickup_failed.emit("Backpack is full")
