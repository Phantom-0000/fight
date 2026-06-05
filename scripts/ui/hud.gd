extends CanvasLayer

signal restart_requested
signal pause_requested
signal resume_requested
signal main_menu_requested

@onready var hp_bar: ProgressBar = $Root/HPBar
@onready var mp_bar: ProgressBar = $Root/MPBar
@onready var hp_label: Label = $Root/HPLabel
@onready var mp_label: Label = $Root/MPLabel
@onready var stats_text: Label = $Root/StatsPanel/StatsText
@onready var message_label: Label = $Root/MessageLabel
@onready var reward_panel: Panel = $Root/RewardPanel
@onready var reward_title: Label = $Root/RewardPanel/RewardTitle
@onready var reward_details: Label = $Root/RewardPanel/RewardDetails
@onready var restart_button: Button = $Root/RestartButton
@onready var pause_button: Button = $Root/PauseButton
@onready var pause_overlay: Control = $Root/PauseOverlay
@onready var resume_button: Button = $Root/PauseOverlay/MenuPanel/ResumeButton
@onready var menu_restart_button: Button = $Root/PauseOverlay/MenuPanel/MenuRestartButton
@onready var failure_panel: Panel = $Root/FailurePanel
@onready var failure_label: Label = $Root/FailurePanel/FailureLabel
@onready var retry_button: Button = $Root/FailurePanel/RetryButton
@onready var failure_main_menu_button: Button = $Root/FailurePanel/FailureMainMenuButton
@onready var completion_panel: Panel = $Root/CompletionPanel
@onready var completion_label: Label = $Root/CompletionPanel/CompletionLabel
@onready var main_menu_button: Button = $Root/CompletionPanel/MainMenuButton

var _message_timer: float = 0.0
var _reward_timer: float = 0.0
var _bound_stats: CombatStats = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	message_label.visible = false
	reward_panel.visible = false
	pause_overlay.visible = false
	failure_panel.visible = false
	completion_panel.visible = false
	restart_button.pressed.connect(_on_restart_button_pressed)
	pause_button.pressed.connect(_on_pause_button_pressed)
	resume_button.pressed.connect(_on_resume_button_pressed)
	menu_restart_button.pressed.connect(_on_restart_button_pressed)
	retry_button.pressed.connect(_on_restart_button_pressed)
	failure_main_menu_button.pressed.connect(_on_main_menu_button_pressed)
	main_menu_button.pressed.connect(_on_main_menu_button_pressed)
	set_process(false)


func bind_player(player) -> void:
	var stats = player.stats
	_bound_stats = stats
	stats.hp_changed.connect(_on_hp_changed)
	stats.mp_changed.connect(_on_mp_changed)
	player.died.connect(_on_player_died)
	_on_hp_changed(stats.hp, stats.max_hp)
	_on_mp_changed(stats.mp, stats.max_mp)
	refresh_stats_panel()


func show_message(text: String, duration: float = 2.0) -> void:
	message_label.text = text
	message_label.visible = text.length() > 0
	_message_timer = duration
	_update_process_state()


func show_reward_change(title: String, details: String, duration: float = 3.0) -> void:
	reward_title.text = title
	reward_details.text = details if details.length() > 0 else "Permanent attributes increased"
	reward_panel.visible = true
	_reward_timer = duration
	_update_process_state()


func show_completion(text: String = "Congratulations! Game Clear!") -> void:
	completion_label.text = text
	failure_panel.visible = false
	completion_panel.visible = true


func show_failure(text: String = "You Died") -> void:
	failure_label.text = text
	message_label.visible = false
	reward_panel.visible = false
	pause_overlay.visible = false
	completion_panel.visible = false
	failure_panel.visible = true
	get_tree().paused = true


func refresh_stats_panel() -> void:
	if _bound_stats == null:
		stats_text.text = "ATK  0    DEF  0    SPD  0"
		return
	stats_text.text = "ATK  %d    DEF  %d    SPD  %d" % [
		_bound_stats.attack,
		_bound_stats.defense,
		int(round(_bound_stats.move_speed)),
	]


func _process(delta: float) -> void:
	if _message_timer > 0.0:
		_message_timer -= delta
	if _message_timer <= 0.0:
		message_label.visible = false
	if _reward_timer > 0.0:
		_reward_timer -= delta
	if _reward_timer <= 0.0:
		reward_panel.visible = false
	_update_process_state()


func _on_hp_changed(current: int, maximum: int) -> void:
	hp_bar.max_value = maximum
	hp_bar.value = current
	hp_label.text = "HP  %d / %d" % [current, maximum]
	refresh_stats_panel()


func _on_mp_changed(current: int, maximum: int) -> void:
	mp_bar.max_value = maximum
	mp_bar.value = current
	mp_label.text = "MP  %d / %d" % [current, maximum]
	refresh_stats_panel()


func _on_player_died() -> void:
	show_failure("You Died")


func _on_restart_button_pressed() -> void:
	get_tree().paused = false
	pause_overlay.visible = false
	completion_panel.visible = false
	failure_panel.visible = false
	reward_panel.visible = false
	restart_requested.emit()


func _on_pause_button_pressed() -> void:
	pause_overlay.visible = true
	pause_requested.emit()


func _on_resume_button_pressed() -> void:
	get_tree().paused = false
	pause_overlay.visible = false
	resume_requested.emit()


func _on_main_menu_button_pressed() -> void:
	get_tree().paused = false
	pause_overlay.visible = false
	completion_panel.visible = false
	failure_panel.visible = false
	reward_panel.visible = false
	main_menu_requested.emit()


func _update_process_state() -> void:
	set_process(_message_timer > 0.0 or _reward_timer > 0.0)
