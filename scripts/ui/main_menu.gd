extends Control

const FIRST_LEVEL_SCENE := "res://scenes/levels/Level01.tscn"

@onready var start_button: Button = $MenuPanel/StartButton
@onready var end_button: Button = $MenuPanel/EndButton


func _ready() -> void:
	get_tree().paused = false
	start_button.pressed.connect(_on_start_button_pressed)
	end_button.pressed.connect(_on_end_button_pressed)
	start_button.grab_focus()


func _on_start_button_pressed() -> void:
	PlayerProgress.reset_session()
	get_tree().change_scene_to_file(FIRST_LEVEL_SCENE)


func _on_end_button_pressed() -> void:
	get_tree().quit()
