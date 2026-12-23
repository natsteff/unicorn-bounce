extends Node

const CUES := [
	"ball-1", "ball-2", "ball-3", "dirt", "stone", "wood", "spring", "lift",
	"crumble", "spark", "charge", "sputter", "out", "checkpoint", "fall",
	"retry", "click", "cast", "seal", "beacon", "wind", "fire",
]
const SILENT := -58.0
var streams: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var wind: AudioStreamPlayer
var fire: AudioStreamPlayer
var music: AudioStreamPlayer
var voice_cursor := 0
var bounce_index := 0

func _ready() -> void:
	for cue in CUES:
		streams[cue] = load("res://sfx/%s.ogg" % cue)
	for i in range(12):
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)
	wind = make_loop("wind")
	fire = make_loop("fire")
	music = make_loop_from(preload("res://music/enchanted.ogg"))

func make_loop(cue: String) -> AudioStreamPlayer:
	return make_loop_from(streams[cue] as AudioStreamOggVorbis)

func make_loop_from(stream: AudioStreamOggVorbis) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	stream.loop = true
	player.stream = stream
	player.volume_db = SILENT
	add_child(player)
	return player

func soundtrack(delta: float, active: bool, paused: bool, finale_time: float) -> void:
	if music.stream_paused != paused:
		music.stream_paused = paused
	if paused:
		return
	var target := -17.0 if active else SILENT
	if finale_time >= 0.0:
		target = lerpf(-22.0, -15.0, smoothstep(2.0, 10.0, finale_time))
	fade_loop(music, target, delta)

func play(cue: String, db: float, pitch := 1.0, variation := 0.025) -> void:
	var player := voices[voice_cursor]
	for i in voices.size():
		var index := (voice_cursor + i) % voices.size()
		if not voices[index].playing:
			player = voices[index]
			voice_cursor = index
			break
	voice_cursor = (voice_cursor + 1) % voices.size()
	player.stop()
	player.stream = streams[cue]
	player.volume_db = db
	player.pitch_scale = pitch + randf_range(-variation, variation)
	player.play()

func bounce(material: String, height_gain := 1.0) -> void:
	bounce_index = bounce_index % 3 + 1
	play("ball-%d" % bounce_index, -20.0, height_gain, 0.055)
	play(material, -24.0, 1.0, 0.085)

func ambience(delta: float, altitude: float, playing: bool, finale_time: float) -> void:
	var exposure := smoothstep(0.0, 4500.0, altitude)
	var wind_target := lerpf(-37.0, -26.0, exposure) if playing else SILENT
	var fire_target := SILENT
	if finale_time >= 0.0:
		var reveal := smoothstep(3.2, 10.5, finale_time)
		wind_target = lerpf(-38.0, -30.0, reveal)
		if finale_time >= 0.7:
			fire_target = lerpf(-14.0, -37.0, reveal)
	wind.pitch_scale = lerpf(0.9, 1.1, exposure)
	fade_loop(wind, wind_target, delta)
	fade_loop(fire, fire_target, delta)

func fade_loop(player: AudioStreamPlayer, target: float, delta: float) -> void:
	if target > SILENT and not player.playing:
		player.play()
	player.volume_db = move_toward(player.volume_db, target, delta * 52.0)
	if player.volume_db <= SILENT and player.playing:
		player.stop()
