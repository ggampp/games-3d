extends Node
## Sons do jogo. As gravações ficam em res://sons/, com variações numeradas
## (fuzil_1.ogg, fuzil_2.ogg...); cada disparo sorteia uma. O resto é sintetizado.

## Volume de cada gravação, em dB, sobre o arquivo já normalizado.
const RECORDED := {
	"fuzil": 0.0, "carabina": -9.0, "metralhadora": 1.0, "pistola": -1.0, "revolver": 1.0, "pistola_silenciada": -11.0,
	"escopeta": 3.0, "inimigo": 0.0, "explosao": 8.0, "bomba": -8.0, "recarga": -9.0, "troca": -11.0, "capsula": -18.0,
	"madeira": -9.0, "pedra": -11.0, "terra": -14.0, "metal": -13.0, "lasca": -17.0,
	"estalo": 1.0, "quebra": 0.0, "queda": 4.0, "racha": 1.0, "pano": -3.0,
}
const RATE := 22050
var bank := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_breaks()
	for id: String in RECORDED:
		if bank.has(id) and not ResourceLoader.exists("res://sons/%s_1.ogg" % id):
			continue # sintetizado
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


## Sons do cenário quebrando, feitos de ruído e estalos. Uma gravação em res://sons/
## com o mesmo nome (madeira_1.ogg...) toma o lugar.
func _make_breaks() -> void:
	bank.madeira = _variants(3, 0.16, func(t: float) -> float: return _soft(0.5) * exp(-t * 60.0) * 1.3 + _snap(t, 0.02, 0.8))
	bank.pedra = _variants(3, 0.14, func(t: float) -> float: return _n() * exp(-t * 130.0) * 0.7 + _soft(0.35) * exp(-t * 45.0) * 0.5)
	bank.terra = _variants(3, 0.18, func(t: float) -> float: return _soft(0.16) * exp(-t * 32.0) * 1.8)
	bank.metal = _variants(3, 0.3, func(t: float) -> float: return _n() * exp(-t * 150.0) * 0.5 + (sin(TAU * 2310.0 * t) + sin(TAU * 3470.0 * t) * 0.6) * exp(-t * 22.0) * 0.16)
	bank.lasca = _variants(3, 0.1, func(t: float) -> float: return _soft(0.45) * exp(-t * 70.0) * 1.2)
	bank.estalo = _variants(2, 1.1, func(t: float) -> float: return _snap(t, 0.012 + t * 0.012, 1.0) * exp(-t * 1.6) + _soft(0.3) * exp(-t * 14.0) * 0.9)
	bank.quebra = _variants(3, 0.6, func(t: float) -> float: return _soft(0.5) * exp(-t * 20.0) * 1.2 + _snap(t, 0.02, 0.9) * exp(-t * 5.0))
	bank.racha = _variants(2, 0.8, func(t: float) -> float: return _soft(0.28) * exp(-t * 12.0) * 1.7 + _snap(t, 0.012, 0.6) * exp(-t * 4.5))
	bank.queda = _variants(2, 1.7, func(t: float) -> float: return _soft(0.1) * exp(-t * 6.0) * 2.4 + _n() * 0.22 * minf(1.0, t * 12.0) * exp(-t * 2.6) + _snap(t, 0.01, 0.55) * exp(-t * 3.0))
	bank.pano = _variants(1, 0.9, func(t: float) -> float: return _soft(0.22) * sin(minf(t / 0.7, 1.0) * PI) * 1.3)


func _variants(n: int, secs: float, f: Callable) -> Array:
	var out := []
	for i in n:
		_s = 0.0
		_crack = 0.0
		out.append(_make(secs, f))
	return out


var _s := 0.0
## Ruído abafado: quanto menor `k`, mais surdo.
func _soft(k: float) -> float:
	_s = lerpf(_s, _n(), k)
	return _s


var _crack := 0.0
## Estalos secos sorteados ao longo do som.
func _snap(_t: float, chance: float, force: float) -> float:
	if randf() < chance * 0.15:
		_crack = randf_range(0.4, 1.0)
	_crack *= 0.965
	return _n() * _crack * force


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
