extends Node
## A música: um laço por situação, que troca aos poucos conforme a missão esquenta. As faixas vêm de
## models/fontes/vozes/sons.py; o volume é o do canal "Música", em Opções.

const LOOPS := {"base": -9.0, "mata": -12.0, "combate": -9.0, "fuga": -7.0} ## faixa -> volume
const ENDS := {"vitoria": -5.0, "derrota": -6.0} ## fecho da missão, tocado uma vez
const COOL := 14.0 ## segundos sem luta até a música baixar
const FADE_IN := 0.9 ## quanto do volume entra por segundo; a saída é mais lenta, para uma faixa cobrir a outra
const FADE_OUT := 0.35

var now := "" ## faixa que deve soar; vazio é silêncio
var _players := {}
var _gain := {} ## faixa -> de 0 a 1
var _end: AudioStreamPlayer
var _hot := 0.0 ## quanto falta para a luta contar como acabada
var _look := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: String in LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://sons/musica_%s_1.ogg" % id)
		p.stream.loop = true
		p.bus = "Música"
		add_child(p)
		_players[id] = p
		_gain[id] = 0.0
	_end = AudioStreamPlayer.new()
	_end.bus = "Música"
	add_child(_end)
	Game.ended.connect(func(won: bool, _reason: String) -> void: finale("vitoria" if won else "derrota"))


func finale(id: String) -> void:
	_end.stream = load("res://sons/musica_%s_1.ogg" % id)
	_end.volume_db = ENDS[id]
	_end.play()


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		if fighting():
			_hot = COOL
		now = wanted()
	if not get_tree().paused:
		_hot = maxf(0.0, _hot - delta)
	var quiet := 0.45 if get_tree().paused and Game.phase != Game.Phase.BASE else 1.0 # na pausa da missão, a música recua
	for id: String in LOOPS:
		var p: AudioStreamPlayer = _players[id]
		var to := (quiet * level()) if id == now else 0.0
		_gain[id] = move_toward(_gain[id], to, delta * (FADE_IN if to > _gain[id] else FADE_OUT))
		if _gain[id] <= 0.001:
			if p.playing:
				p.stop()
			continue
		if not p.playing:
			p.play()
		p.volume_db = LOOPS[id] + linear_to_db(_gain[id])


## A faixa do momento.
func wanted() -> String:
	if not is_instance_valid(Game.world) or Game.phase in [Game.Phase.ENDED, Game.Phase.RANGE]:
		return ""
	if Game.phase == Game.Phase.BASE:
		return "base"
	if Game.phase == Game.Phase.EXTRACT and Game.alarm:
		return "fuga"
	return "combate" if Game.alarm or _hot > 0.0 else "mata"


## Com o alarme dado, mas ninguém atirando, o combate continua mais baixo.
func level() -> float:
	return 0.5 if now == "combate" and _hot <= 0.0 else 1.0


## Alguém da equipe e algum inimigo estão mesmo lutando?
func fighting() -> bool:
	if Game.phase not in [Game.Phase.LOCATE, Game.Phase.DATA, Game.Phase.EXTRACT] or Game.player == null:
		return false
	for e in Game.enemies:
		if is_instance_valid(e) and not e.dead and e.state == Enemy.State.COMBAT and Game.flat_dist(e.global_position, Game.player.global_position) < 70.0:
			return true
	return false
