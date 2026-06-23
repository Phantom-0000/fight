extends Area2D

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")

@onready var visual: Node2D = $Visual
@onready var amount_label: Label = $Visual/AmountLabel

var amount: int = 0
var _time: float = 0.0


func setup(value: int) -> void:
	amount = max(0, value)
	if is_node_ready():
		_update_label()


func _ready() -> void:
	_update_label()
	body_entered.connect(_on_body_entered)
	call_deferred("_pickup_existing_bodies")


func _process(delta: float) -> void:
	_time += delta
	visual.position.y = sin(_time * 3.0) * 4.0
	visual.rotation = sin(_time * 2.2) * 0.08


func _pickup_existing_bodies() -> void:
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return

	var current_scene := get_tree().current_scene
	var scene_path := ""
	if current_scene != null:
		scene_path = String(current_scene.scene_file_path)
	var recovered := PlayerProgress.reclaim_fallen_souls(scene_path)
	if recovered <= 0:
		return

	FeedbackUtil.spawn_text(body, "+%d Souls" % recovered, Color(1.0, 0.82, 0.28, 1.0), Vector2(0.0, -96.0))
	SoundManager.play_reward()
	queue_free()


func _update_label() -> void:
	if amount_label != null:
		amount_label.text = str(amount)
