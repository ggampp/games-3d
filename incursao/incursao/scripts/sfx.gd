extends Node
## Sons do jogo. As gravações ficam em res://sons/, com variações numeradas
## (fuzil_1.ogg, fuzil_2.ogg...); cada disparo sorteia uma. O resto é sintetizado.

## Volume de cada gravação, em dB, sobre o arquivo já normalizado.
const RECORDED := {
	"fuzil": 0.0, "carabina": -9.0, "metralhadora": 1.0, "pistola": -1.0, "revolver": 1.0, "pistola_silenciada": -11.0,
	"escopeta": 3.0, "inimigo": 0.0, "explosao": 8.0, "bomba": -8.0, "recarga": -9.0, "troca": -11.0, "capsula": -18.0,
	# impactos e quebras, por material
	"madeira": -7.0, "pedra": -8.0, "terra": -12.0, "metal": -9.0, "aco": -4.0, "vidro": -3.0, "lata": -6.0,
	"borracha": -8.0, "palha": -8.0, "barro": -3.0, "fruta": -3.0, "lasca": -17.0,
	"estalo": 1.0, "quebra": 0.0, "queda": 5.0, "racha": 1.0, "pano": -3.0,
}
const RATE := 22050
var bank := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: String in RECORDED:
		bank[id] = []
		var i := 1
		while ResourceLoader.exists("res://sons/%s_%d.ogg" % [id, i]):
			bank[id].append(load("res://sons/%s_%d.ogg" % [id, i]))
			i += 1
	bank.hit = _make(0.05, func(t: float) -> float: return sin(TAU * 1500.0 * t) * exp(-t * 70.0) * 0.5)
	bank.click = _make(0.06, func(t: float) -> float: return _n() * exp(-t * 120.0) * 0.5 + sin(TAU * 700.0 * t) * exp(-t * 90.0) * 0.3)
	bank.radio = _make(0.35, func(t: float) -> float: return (_n() * 0.25 + sin(TAU * 1100.0 * t) * 0.2) * (1.0 if fmod(t, 0.14) < 0.09 else 0.0))
	bank.alarm = _make(4.0, func(t: float) -> float: return sin(TAU * (520.0 * t + 40.0 * sin(TAU * 0.75 * t))) * 0.45 * minf(1.0, (4.0 - t)))
	var amb := _make(6.0, func(t: float) -> float: return _wind() * 0.5 + sin(TAU * 4200.0 * t) * 0.012 * maxf(0.0, sin(TAU * 11.0 * t)) * maxf(0.0, sin(TAU * t / 3.0)))
	amb.loop_mode = AudioStreamWAV.LOOP_FORWARD
	amb.loop_end = int(6.0 * RATE)
	var p := AudioStreamPlayer.new()
	p.stream = amb
	p.volume_db = -14.0
	add_child(p)
	p.play()


var _w := 0.0
func _wind() -> float:
	_w = lerpf(_w, _n(), 0.03)
	return _w


func _n() -> float:
	return randf_range(-1.0, 1.0)


func _make(secs: float, f: Callable) -> AudioStreamWAV:
	var n := int(secs * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE), -1.0, 1.0) * 30000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s


func _pick(id: String) -> AudioStream:
	var b: Variant = bank[id]
	return b.pick_random() if b is Array else b


func play(id: String, db := 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _pick(id)
	p.volume_db = db + RECORDED.get(id, 0.0)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## `secs` estica ou encurta o som para caber no tempo dado (recarga); `wait` atrasa o início; `pitch` muda o tom.
func play_at(id: String, pos: Vector3, db := 0.0, secs := 0.0, wait := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _pick(id)
	p.volume_db = db + RECORDED.get(id, 0.0)
	p.unit_size = 14.0
	p.max_distance = 160.0
	p.pitch_scale = randf_range(0.96, 1.04) * pitch if secs <= 0.0 else clampf(p.stream.get_length() / secs, 0.7, 1.6)
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	if wait > 0.0:
		get_tree().create_timer(wait).timeout.connect(p.play)
	else:
		p.play()
