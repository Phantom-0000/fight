extends Node

const SAMPLE_RATE: float = 22050.0
const BASE_VOLUME: float = 0.22

var _last_played: Dictionary = {}


func play_attack() -> void:
	if _can_play("attack", 0.06):
		_play_tone(520.0, 0.055, -28.0)


func play_skill() -> void:
	if _can_play("skill", 0.12):
		_play_sequence([520.0, 690.0], [0.055, 0.075], -29.0)


func play_dodge() -> void:
	if _can_play("dodge", 0.1):
		_play_tone(430.0, 0.045, -33.0)


func play_enemy_attack() -> void:
	if _can_play("enemy_attack", 0.12):
		_play_tone(330.0, 0.06, -30.0)


func play_hit() -> void:
	if _can_play("hit", 0.05):
		_play_tone(210.0, 0.075, -27.0)


func play_player_hurt() -> void:
	if _can_play("player_hurt", 0.18):
		_play_tone(150.0, 0.11, -27.0)


func play_enemy_down() -> void:
	if _can_play("enemy_down", 0.16):
		_play_tone(120.0, 0.16, -28.0)


func play_reward() -> void:
	if _can_play("reward", 0.35):
		_play_sequence([620.0, 830.0], [0.08, 0.11], -28.0)


func play_heal() -> void:
	if _can_play("heal", 0.2):
		_play_sequence([430.0, 560.0], [0.07, 0.09], -29.0)


func play_aoe_cast() -> void:
	if _can_play("aoe_cast", 0.3):
		_play_tone(190.0, 0.16, -31.0)


func play_aoe_burst() -> void:
	if _can_play("aoe_burst", 0.25):
		_play_tone(95.0, 0.18, -26.0)


func play_level_clear() -> void:
	if _can_play("level_clear", 0.6):
		_play_sequence([520.0, 660.0, 780.0], [0.08, 0.08, 0.14], -29.0)


func play_restart() -> void:
	if _can_play("restart", 0.2):
		_play_tone(300.0, 0.05, -32.0)


func _can_play(key: String, cooldown: float) -> bool:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	var last_time: float = float(_last_played.get(key, -999.0))
	if now - last_time < cooldown:
		return false
	_last_played[key] = now
	return true


func _play_sequence(frequencies: Array, durations: Array, volume_db: float) -> void:
	var count: int = frequencies.size()
	if durations.size() < count:
		count = durations.size()
	for index in range(count):
		var frequency: float = float(frequencies[index])
		var duration: float = float(durations[index])
		_play_tone(frequency, duration, volume_db)
		await get_tree().create_timer(duration * 0.72).timeout


func _play_tone(frequency: float, duration: float, volume_db: float) -> void:
	var player := AudioStreamPlayer.new()
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = SAMPLE_RATE
	stream.buffer_length = maxf(0.2, duration + 0.08)
	player.stream = stream
	player.volume_db = volume_db
	add_child(player)
	player.play()

	var playback := player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		player.queue_free()
		return

	var frame_count: int = int(duration * SAMPLE_RATE)
	var attack_time: float = minf(0.012, duration * 0.25)
	var release_time: float = minf(0.045, duration * 0.45)
	for frame in range(frame_count):
		var time: float = float(frame) / SAMPLE_RATE
		var envelope: float = _envelope(time, duration, attack_time, release_time)
		var sample: float = sin(TAU * frequency * time) * envelope * BASE_VOLUME
		playback.push_frame(Vector2(sample, sample))

	get_tree().create_timer(duration + 0.12).timeout.connect(player.queue_free)


func _envelope(time: float, duration: float, attack_time: float, release_time: float) -> float:
	var attack: float = 1.0
	if attack_time > 0.0:
		attack = clamp(time / attack_time, 0.0, 1.0)

	var release: float = 1.0
	if release_time > 0.0:
		release = clamp((duration - time) / release_time, 0.0, 1.0)

	return minf(attack, release)
