extends Area2D

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")

@export var heal_amount: int = 20

@onready var visual: Node2D = $Visual

var _time: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	call_deferred("_pickup_existing_bodies")


func _process(delta: float) -> void:
	_time += delta
	visual.position.y = sin(_time * 3.5) * 3.0


func _pickup_existing_bodies() -> void:
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return

	var stats := body.get_node_or_null("Stats") as CombatStats
	if stats == null or stats.hp >= stats.max_hp:
		return

	var previous_hp := stats.hp
	stats.set_hp(stats.hp + heal_amount)
	var actual_heal := stats.hp - previous_hp
	if actual_heal > 0:
		FeedbackUtil.spawn_text(body, "+%d HP" % actual_heal, Color(0.25, 1.0, 0.45, 1.0), Vector2(0.0, -92.0))
		SoundManager.play_heal()
		queue_free()
