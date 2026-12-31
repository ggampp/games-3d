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
	# bichos (o volume de cada um está em scripts/bicho.gd)
	"sapo": 0.0, "esquilo": 0.0, "saira": 0.0, "sagui": 0.0, "jaguatirica": 0.0, "quati": 0.0, "tatu": 0.0, "paca": 0.0,
	"arara": 0.0, "tucano": 0.0, "galo": 0.0, "harpia": 0.0, "mico": 0.0, "prego": 0.0, "cheiro": 0.0, "bugio": 0.0,
	"onca": 0.0, "queixada": 0.0, "aranha": 0.0, "veado": 0.0,
	"asas": 0.0, "asas_grandes": 0.0, "folhagem": 0.0,
	"agua": -9.0, "mergulho": -3.0, # travessia do rio
	"moto_liga": -7.0, "moto_desliga": -9.0, "quadri_liga": -7.0, "quadri_desliga": -9.0, "derrapa": -6.0, "batida": -2.0, # os laços do motor ficam em vehicle.gd
	"lancha_liga": -5.0, "lancha_desliga": -8.0, "popa_liga": -6.0, "popa_desliga": -8.0, "batida_metal": -3.0, "batida_agua": -7.0, "encalha": -6.0, # barcos (boat.gd)
	"jipe_liga": -6.0, "jipe_desliga": -9.0, "suspensao": -5.0, "poca": -4.0, "muda": -4.0,
	"heli_liga": 0.0, "heli_desliga": 0.0,
	"corda_joga": 0.0, "corda_desce": -1.0, "corda_chega": -4.0, "corda_cai": -1.0,
	"passo_terra": -9.0, "passo_folha": -9.0, "passo_tabua": -10.0, "passo_piso": -12.0, "corre_terra": -7.0, "corre_folha": -8.0, # um passo por arquivo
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
	for bus: String in ["Ambiente", "Música", "Vozes"]: # à parte, para as opções mexerem em cada um
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_jungle = AudioStreamPlayer.new() # insetos e aves ao longe, sem parar
	_jungle.volume_db = JUNGLE
	_jungle.bus = "Ambiente"
	add_child(_jungle)
	ambience("mata")


## Som de fundo do tema: "mata" é gravação; "vento" é sintetizado, em rajadas lentas.
func ambience(id: String) -> void:
	if id == _where:
		return
	_where = id
	if id == "vento":
		var low := [0.0, 0.0]
		var wav := _make(12.0, func(t: float) -> float:
			var gust := 0.55 + 0.30 * sin(TAU * t / 12.0) + 0.15 * sin(TAU * t / 4.0 + 1.0) # volta ao começo sem emenda
			low[0] += (_n() - low[0]) * (0.03 + 0.05 * gust)
			low[1] += (low[0] - low[1]) * 0.35
			return low[1] * gust * 3.4)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(12.0 * RATE)
		_jungle.stream = wav
	else:
		_jungle.stream = load("res://sons/%s_1.ogg" % id)
		_jungle.stream.loop = true
	_jungle.play()


## Chuva: chiado abafado contínuo, com pingos nas folhas.
func rain(on: bool) -> void:
	if on and _rain == null:
		var low := [0.0]
		var tick := [0.0]
		var wav := _make(4.0, func(t: float) -> float:
			low[0] += (_n() - low[0]) * 0.42
			if randf() < 0.004:
				tick[0] = randf_range(0.3, 1.0)
			tick[0] *= 0.93
			return (low[0] * 0.5 + _n() * tick[0] * 0.35) * 0.55)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(4.0 * RATE)
		_rain = AudioStreamPlayer.new()
		_rain.stream = wav
		_rain.volume_db = -17.0
		_rain.bus = "Ambiente"
		add_child(_rain)
	if _rain:
		_rain.playing = on


var _rain: AudioStreamPlayer
const JUNGLE := -19.0
var calm := 0.0 ## friagem ou fumaça: os bichos se calam; de 0 a 1 (chave "calm" do clima)
var _jungle: AudioStreamPlayer
var _where := ""


## A mata se cala depois de um tiro e volta aos poucos.
func jungle(hush: float) -> void:
	_jungle.volume_db = lerpf(_jungle.volume_db, JUNGLE - 9.0 * calm - 14.0 * smoothstep(0.0, 6.0, hush), 0.04)


## Voz de bicho: `unit` é o alcance; o rugido do bugio atravessa o mapa.
func voice(id: String, pos: Vector3, db: float, unit: float, pitch := 1.0) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(pos) > unit * 7.0 or _voices > 9:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = _pick(id)
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = unit * 7.0
	p.pitch_scale = pitch
	p.attenuation_filter_cutoff_hz = 9000.0
	add_child(p)
	p.global_position = pos
	_voices += 1
	p.finished.connect(func() -> void:
		_voices -= 1
		p.queue_free())
	p.play()


var _voices := 0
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


## Passo: som curto e de perto, com um teto de quantos soam juntos. Correndo, há gravação própria em
## terra e folha; nos outros pisos é a de andar, mais forte.
func foot(floor_: String, pos: Vector3, db: float, pitch: float, run := false) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _feet > 11 or cam.global_position.distance_to(pos) > STEP_REACH:
		return
	var id := ("corre_" if run and bank.has("corre_" + floor_) else "passo_") + floor_
	var p := AudioStreamPlayer3D.new()
	p.stream = _pick(id)
	p.volume_db = db + RECORDED[id] + randf_range(-1.5, 1.0)
	p.unit_size = 5.0
	p.max_distance = STEP_REACH
	p.pitch_scale = pitch * randf_range(0.93, 1.07)
	add_child(p)
	p.global_position = pos
	_feet += 1
	p.finished.connect(func() -> void:
		_feet -= 1
		p.queue_free())
	p.play()


const STEP_REACH := 28.0
var _feet := 0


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
