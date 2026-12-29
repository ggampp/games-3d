extends Node
## As falas curtas da equipe e do rádio. Os arquivos são sons/voz_<quem>_<fala>_<n>.ogg, feitos por
## models/fontes/vozes/sons.py. Quem o jogador comanda soa perto; os companheiros, de onde estão; o rádio, no ouvido.
## Ninguém fala por cima de ninguém: a equipe tem uma voz por vez, e o rádio faz fila.

const WHO := ["batedora", "lider", "pesado", "radio"]
## Segundos até a mesma fala poder se repetir, dita por qualquer um. As que não estão aqui esperam REST.
const AGAIN := {"recarga": 7.0, "abate": 9.0, "certo": 3.0, "alarme": 30.0, "acampamento": 60.0, "onda": 20.0, "motor": 25.0, "municao": 45.0, "socorre": 8.0,
	"marca": 4.0, "avancem": 1.5, "fogo": 1.5, "comigo": 1.5, "segurem": 1.5}
const REST := 6.0
const GAP := 0.5 ## respiro entre uma fala da equipe e a próxima
## Estas passam na frente e cortam a fala comum que estiver no ar.
const URGENT := ["ferido", "alarme", "morteiro", "supressao", "avancem", "fogo", "comigo", "segurem"]
const HUSH := -9.0 ## sem luta, falam baixo

var bank := {} ## "lider_recarga" -> gravações
var last := "" ## a última fala dita, para os testes
var _said := {} ## fala -> quando
var _voice: Node ## quem está falando agora: AudioStreamPlayer ou AudioStreamPlayer3D
var _speaker := ""
var _urgent := false
var _free_at := 0.0
var _radio: AudioStreamPlayer
var _queue: Array[Dictionary] = []
var _radio_free := 0.0
var _t := 0.0


func _ready() -> void:
	for f: String in ResourceLoader.list_directory("res://sons"):
		if f.begins_with("voz_") and f.ends_with(".ogg"):
			var id := f.trim_prefix("voz_").get_basename()
			id = id.left(id.rfind("_"))
			if not bank.has(id):
				bank[id] = []
			bank[id].append(load("res://sons/" + f))
	_radio = AudioStreamPlayer.new()
	_radio.bus = "Vozes"
	_radio.volume_db = -5.0
	add_child(_radio)


## Missão nova: ninguém herda a fala da anterior.
func clear() -> void:
	_said.clear()
	_queue.clear()
	_free_at = 0.0
	_radio_free = 0.0
	_drop()
	if _radio:
		_radio.stop()


func _physics_process(delta: float) -> void: # para na pausa, como o jogo
	_t += delta
	if _queue and _t >= _radio_free:
		var next: Dictionary = _queue[0]
		if _t >= next.at:
			_queue.pop_front()
			_radio.stream = next.sound
			_radio.play()
			_radio_free = _t + next.sound.get_length() + 0.4
			last = "radio_" + next.line


## `who` diz `line`. `chance` cala parte das vezes, para não cansar. Devolve se falou.
func team(who: Operative, line: String, chance := 1.0) -> bool:
	if who == null or who.dead or (who.downed and line != "ferido") or not bank.has(who.id + "_" + line):
		return false
	if _t < _said.get(line, -99.0) + float(AGAIN.get(line, REST)) or randf() > chance:
		return false
	var rush := line in URGENT
	if _t < _free_at and not (rush and not _urgent):
		return false
	_drop()
	var sound: AudioStream = bank[who.id + "_" + line].pick_random()
	var db := 0.0 if Game.weapons_free() or line in ["marca", "acampamento"] else HUSH
	if who == Game.player:
		var p := AudioStreamPlayer.new()
		p.volume_db = db - 4.0
		_voice = p
		add_child(p)
	else:
		var p := AudioStreamPlayer3D.new()
		p.volume_db = db + 2.0
		p.unit_size = 9.0
		p.max_distance = 90.0
		p.position = Vector3.UP * 1.6
		_voice = p
		who.add_child(p)
	_voice.stream = sound
	_voice.bus = "Vozes"
	_voice.finished.connect(_voice.queue_free)
	_voice.play()
	_said[line] = _t
	_speaker = who.id
	_urgent = rush
	_free_at = _t + sound.get_length() + GAP
	last = who.id + "_" + line
	return true


## Um companheiro de pé, o mais perto de quem o jogador comanda, diz a fala.
func mate(line: String, chance := 1.0, wait := 0.0) -> void:
	if wait > 0.0:
		await get_tree().create_timer(wait, false).timeout
	var near: Operative = null
	for o in Game.squad:
		if is_instance_valid(o) and o != Game.player and o.active() and (near == null or Game.flat_dist(o.global_position, Game.player.global_position) < Game.flat_dist(near.global_position, Game.player.global_position)):
			near = o
	team(near, line, chance)


## Qualquer um da equipe que esteja de pé.
func anyone(line: String, chance := 1.0) -> void:
	var up := Game.squad.filter(func(o: Operative) -> bool: return o.active())
	if up:
		team(up.pick_random(), line, chance)


## O rádio entra na fila; `wait` dá tempo para o que acabou de acontecer.
func radio(line: String, wait := 0.0) -> void:
	if not bank.has("radio_" + line) or _t < _said.get("radio_" + line, -99.0) + REST:
		return
	_said["radio_" + line] = _t
	_queue.append({"line": line, "at": _t + wait, "sound": bank["radio_" + line].pick_random()})
	while _queue.size() > 2: # notícia velha não interessa mais
		_queue.pop_front()


func _drop() -> void:
	if is_instance_valid(_voice):
		_voice.queue_free()
	_voice = null
