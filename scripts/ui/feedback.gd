extends RefCounted

const FLOATING_TEXT_SCENE := preload("res://scenes/ui/FloatingText.tscn")


static func spawn_text(anchor: Node2D, text: String, color: Color, offset: Vector2 = Vector2.ZERO) -> void:
	if anchor == null or anchor.get_tree() == null:
		return

	var floating_text = FLOATING_TEXT_SCENE.instantiate()
	anchor.add_child(floating_text)
	if floating_text is Node2D:
		(floating_text as Node2D).position = offset
	floating_text.call("setup", text, color)
