extends RefCounted

const SOUL_DROP_SCENE: PackedScene = preload("res://scenes/items/SoulDrop.tscn")


static func spawn_for_current_scene(root: Node) -> Node:
	if root == null or not root.is_inside_tree():
		return null

	var current_scene := root.get_tree().current_scene
	if current_scene == null:
		return null

	var scene_path := String(current_scene.scene_file_path)
	if scene_path.is_empty() or not PlayerProgress.has_fallen_souls_for_scene(scene_path):
		return null

	var amount := PlayerProgress.get_fallen_souls_amount()
	if amount <= 0:
		return null

	var drop := SOUL_DROP_SCENE.instantiate()
	current_scene.add_child(drop)
	if drop.has_method("setup"):
		drop.call("setup", amount)
	if drop is Node2D:
		(drop as Node2D).global_position = PlayerProgress.get_fallen_souls_position()
	return drop
