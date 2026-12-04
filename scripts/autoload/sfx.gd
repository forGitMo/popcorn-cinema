extends Node
## Soundeffekte (Autoload "Sfx"). Noch ohne Audiodateien: Die Töne werden beim Start
## aus einfachen Wellenformen erzeugt (Platzhalter, bis echte Sounds kommen).
##   Sfx.play("pop")                  # überall hörbar
##   Sfx.play("pay", global_position)  # räumlich, an einer Stelle in der Wäscherei

const RATE := 22050

var _streams := {}
var _last_played := {}


func _ready() -> void:
	_streams["pop"] = _make([[520.0, 180.0, 0.07]], 0.5, 0.0)
	_streams["throw"] = _make([[300.0, 600.0, 0.12]], 0.25, 0.6)
	_streams["pay"] = _make([[988.0, 988.0, 0.07], [1319.0, 1319.0, 0.12]], 0.35, 0.0)
	_streams["buy"] = _make([[523.0, 523.0, 0.08], [659.0, 659.0, 0.08], [784.0, 784.0, 0.08], [1047.0, 1047.0, 0.18]], 0.35, 0.0)
	_streams["deny"] = _make([[200.0, 150.0, 0.15]], 0.3, 0.0)
	_streams["move"] = _make([[392.0, 392.0, 0.1], [523.0, 523.0, 0.1], [659.0, 659.0, 0.1], [784.0, 784.0, 0.1], [1047.0, 1047.0, 0.3]], 0.35, 0.0)
	_streams["scrub"] = _make([[900.0, 700.0, 0.08]], 0.15, 0.85)
	_streams["splash"] = _make([[400.0, 150.0, 0.4]], 0.35, 0.8)
	_streams["thud"] = _make([[110.0, 45.0, 0.5]], 0.6, 0.2)
	_streams["spin"] = _make([[150.0, 600.0, 1.5], [600.0, 600.0, 1.5], [600.0, 200.0, 1.5]], 0.25, 0.3)
	_streams["fanfare"] = _make([[523.0, 523.0, 0.15], [523.0, 523.0, 0.1], [523.0, 523.0, 0.1], [784.0, 784.0, 0.5], [659.0, 659.0, 0.15], [784.0, 784.0, 0.6]], 0.4, 0.0)


## Spielt einen Effekt. Derselbe Effekt höchstens alle 40 ms, damit z. B. das
## Schrubben nicht zum Dauerrauschen wird.
func play(sound: String, at = null) -> void:
	if not _streams.has(sound) or DisplayServer.get_name() == "headless":
		return
	var now := Time.get_ticks_msec()
	if now - _last_played.get(sound, -1000) < 40:
		return
	_last_played[sound] = now
	var scene := get_tree().current_scene
	if at is Vector3 and scene is Node3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = _streams[sound]
		p3.unit_size = 6.0
		p3.pitch_scale = randf_range(0.93, 1.07)
		scene.add_child(p3)
		p3.global_position = at
		p3.finished.connect(p3.queue_free)
		p3.play()
	else:
		var p := AudioStreamPlayer.new()
		p.stream = _streams[sound]
		p.pitch_scale = randf_range(0.95, 1.05)
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()


## Baut einen kurzen Klang aus Tönen [start_hz, end_hz, dauer]. noise mischt Rauschen bei.
func _make(notes: Array, volume: float, noise: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	for note in notes:
		var samples := int(note[2] * RATE)
		var phase := 0.0
		for i in samples:
			var t := float(i) / samples
			var freq: float = lerpf(note[0], note[1], t)
			phase += TAU * freq / RATE
			# Weiche Hüllkurve: schnell an, langsam aus.
			var env := minf(1.0, t * 20.0) * pow(1.0 - t, 1.5)
			var v := (sin(phase) * (1.0 - noise) + randf_range(-1.0, 1.0) * noise) * env * volume
			var s16 := int(clampf(v, -1.0, 1.0) * 32767.0)
			data.append(s16 & 0xFF)
			data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
