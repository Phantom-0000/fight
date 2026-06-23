extends Area2D

const FeedbackUtil := preload("res://scripts/ui/feedback.gd")

@export var restore_amount: int = 20
@export var pickup_id: String = ""

@onready var visual: Node2D = $Visual

var _time: float = 0.0
var _state_id: String = ""


func _ready() -> void:
	_state_id = _get_state_id()
	if PlayerProgress.is_pickup_consumed_since_bonfire(_state_id):
		queue_free()
		return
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
	if stats == null or stats.mp >= stats.max_mp:
		return

	var previous_mp := stats.mp
	stats.set_mp(stats.mp + restore_amount)
	var actual_restore := stats.mp - previous_mp
	if actual_restore > 0:
		FeedbackUtil.spawn_text(body, "+%d MP" % actual_restore, Color(0.35, 0.72, 1.0, 1.0), Vector2(0.0, -92.0))
		SoundManager.play_heal()
		PlayerProgress.mark_pickup_consumed_since_bonfire(_state_id)
		queue_free()


func _get_state_id() -> String:
	if not pickup_id.is_empty():
		return pickup_id
	var current_scene: Node = get_tree().current_scene
	var scene_path := ""
	if current_scene != null:
		scene_path = String(current_scene.scene_file_path)
	return "%s/%s" % [scene_path, String(get_path())]
