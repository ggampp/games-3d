extends RefCounted
const CMU = preload("res://scripts/corpo/banco_cmu.gd")
var clips: Array
var index := []
var clip := -1
var frame := 0
var pose := {}
var tick := 0
var changes := 0
var queries := 0
var usec := 0
var previous := Vector3.ZERO
var _wander := 0 ## acima de zero: anda corrigindo o rumo, como quem segue um caminho
var _course := Vector3.ZERO ## comando que vale para dizer se ele anda firme no mesmo rumo
var predicted := PackedVector3Array()
var source := {}
var fade := 0
var stable_ticks := 0
var measured := false
var stance := "pe"
var fade_len := 6
var gap := Vector3.ZERO ## diferença de altura e de tronco que ainda falta desfazer
var gap_rot := Vector3.ZERO
var gap_t := 99
var _clean := false
var feet_v := [] ## quanto cada pé andou no último passo
var _feet := []
const GAP := 15.0
var part := 0.0 ## fração de quadro: o ciclo anda mais depressa que 60/s se o corpo vem rápido

static var _banks := {} ## o banco é o mesmo para todos os corpos de mesma altura de tornozelo

func _init(height: float):
	measured = true
	var mocap := true
	var key := roundi(height*10000.0)
	tick = randi()%4 # cada soldado procura em um passo diferente
	if _banks.has(key):
		clips = _banks[key][0]
		index = _banks[key][1]
		packs = _banks[key][2]
		return
	clips = CMU.bake(height)
	_banks[key] = [clips,index,packs]
	var indexed := []
	for c in clips.size():
		var bounds: Vector2i
		# Exclui as margens de gravação que repetem o repouso ou o passo constante.
		match clips[c].name:
			"Repouso": bounds = Vector2i(4,5)
			"Ajoelhado": continue # só se chega pelo fim de Ajoelhar
			"Pular": continue # escolhido pelo salto que o corpo está dando
			"Ajoelhar","Levantar": bounds = Vector2i(0,clips[c].frames.size()-3)
			"Marcha","Corrida","Passo","Mira","Tiro","Vau","Agachado","Mira baixa":
				if not mocap and indexed.has(clips[c].name): continue
				indexed.append(clips[c].name)
				bounds = Vector2i(4,4+clips[c].period) if mocap else Vector2i(4,45)
			_: bounds = Vector2i(31,65) if mocap else Vector2i(7,65)
		for i in range(bounds.x,bounds.y,3):
			index.append([c,i,clips[c].frames[i]])

	for k in index.size():
		var entry: Array = index[k]
		var label: String = clips[entry[0]].name
		var family: String = CMU.SETS.get(label,"pe")
		if not packs.has(family): packs[family] = {"rows":PackedVector4Array(),"who":PackedInt32Array(),"flag":PackedInt32Array()}
		var pack: Dictionary = packs[family]
		pack.rows.append_array(_row(entry[2],entry[2].v,entry[2].path))
		pack.who.append(k)
		pack.flag.append((TURN if label in ["Pivô","Curva"] else 0)|(ONCE if clips[entry[0]].period==0 else 0)|(MOVES if label!="Repouso" else 0))

## O custo de um candidato é a distância entre duas linhas destas: cada medida entra multiplicada
## pela raiz do seu peso, sete Vector4 por quadro. É a mesma conta de cost(), em uma fração do tempo.
const TURN := 1
const ONCE := 2
const MOVES := 4
const ROW := 7
static var _w_v := sqrt(0.22)
static var _w_at := sqrt(1.6)
static var _w_to := sqrt(0.7)
static var _w_foot := sqrt(2.8)
static var _w_hip := sqrt(2.0)
static var _w_down := sqrt(0.06)
var packs := {}

static func _row(f: Dictionary, v: Vector3, path: PackedVector3Array) -> PackedVector4Array:
	var a: Vector3 = f.feet[0].ankle*_w_foot
	var b: Vector3 = f.feet[1].ankle*_w_foot
	var h: Vector3 = f.hip*_w_hip
	var p := [path[0]*_w_at,path[2]*_w_at,path[4]*_w_at]
	var d := [path[1]*_w_to,path[3]*_w_to,path[5]*_w_to]
	return PackedVector4Array([
		Vector4(v.x*_w_v,v.z*_w_v,p[2].x,p[2].z),
		Vector4(p[0].x,p[0].z,p[1].x,p[1].z),
		Vector4(d[0].x,d[0].z,d[1].x,d[1].z),
		Vector4(d[2].x,d[2].z,h.x,h.z),
		Vector4(a.x,a.y,a.z,h.y),
		Vector4(b.x,b.y,b.z,0.0),
		Vector4(_w_down if f.feet[0].down else 0.0,_w_down if f.feet[1].down else 0.0,0.0,0.0)])

func wanted(m, want: Vector3) -> String:
	if not measured: return "pe"
	if m.jump>=0: return "pulo"
	var speed: float = m.velocity.length()
	# No raso a água quase não segura: quem corre, corre com a passada de corrida.
	if m.wade>0.08 and not m.crouching and want.length()<5.2: return "agua" if not want.is_zero_approx() or m.velocity.length()>0.30 else "pe"
	if m.crouching:
		if want.is_zero_approx() and speed<0.30: return "joelho"
		return "baixa_mira" if m.aiming else "baixa"
	# Ronda: devagar e sem mirar, anda em vez de trotar.
	if not m.aiming and not want.is_zero_approx() and want.length()<2.6 and speed<3.0: return "passo"
	if stance=="passo" and not m.aiming and want.is_zero_approx() and speed>0.38: return "passo"
	return "mira" if m.aiming and (not want.is_zero_approx() or speed>0.38) else "pe"

static func between(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var f := a.duplicate(true)
	for key in ["hip","rot"]: f[key] = a[key].lerp(b[key],t)
	if a.has("girdle"): f.girdle = a.girdle.lerp(b.girdle,t)
	f.twist = lerp_angle(a.twist,b.twist,t)
	for i in 2:
		for key in ["ankle","knee"]: f.feet[i][key] = a.feet[i][key].lerp(b.feet[i][key],t)
		if a.feet[i].has("swing"): f.feet[i].swing = lerpf(a.feet[i].swing,b.feet[i].swing,t)
		if a.feet[i].has("roll"): f.feet[i].roll = lerpf(a.feet[i].roll,b.feet[i].roll,t)
		for key in ["yaw","tilt"]: f.feet[i][key] = lerpf(a.feet[i][key],b.feet[i][key],t)
	return f

## O salto toca no relógio do corpo; a busca só decide de que lado ele começa.
func _leap(m, change: bool):
	var at := clampi(m.jump-1,0,m.jump_length()-1) # o corpo já avançou este passo
	if change:
		var best := INF
		var pick := -1
		for c in clips.size():
			var k: Dictionary = clips[c]
			if k.name!="Pular" or k.fast!=m.jump_fast or k.high!=m.jump_high: continue
			var value := 0.0
			if not pose.is_empty():
				for leg in 2: value += pose.feet[leg].ankle.distance_squared_to(k.frames[at].feet[leg].ankle)
			if value<best:
				best = value
				pick = c
		use(pick,at,7)
	part = 0.0
	frame = at

## Continua de uma pose que não veio do banco (depois de passar com as mãos).
## `clean`: entra na pose nova de uma vez; quem chamou cuida da emenda.
func resume(from: Dictionary, clean := false):
	_clean = clean
	pose = from
	clip = -1
	stance = "pe"
	_feet = []
	gap_t = 99

func use(c: int, f: int, length: int, level := false):
	clip = c
	frame = f
	source = pose
	fade_len = length
	fade = 0 if pose.is_empty() or _clean else length
	_clean = false
	if not pose.is_empty():
		var target: Dictionary = clips[c].frames[f]
		if level or gap_t<GAP: # refaz a conta se trocar de clipe no meio da descida
			gap = Vector3(0,source.hip.y-target.hip.y,0)
			gap_rot = source.rot-target.rot
			gap_t = 0
	changes += 1

func cost(f: Dictionary, v: Vector3) -> float:
	var path: PackedVector3Array = f.path
	var score := v.distance_squared_to(f.v)*0.22
	for i in [0,2,4]:
		score += predicted[i].distance_squared_to(path[i])*1.6
		score += predicted[i+1].distance_squared_to(path[i+1])*0.7
	if not pose.is_empty():
		for leg in 2:
			var foot: Dictionary = pose.feet[leg]
			score += foot.ankle.distance_squared_to(f.feet[leg].ankle)*2.8
			if foot.down != f.feet[leg].down:
				score += 0.06
		score += pose.hip.distance_squared_to(f.hip)*2.0
	return score

## Profundidade: tira o pé da água até uns 40 cm; daí em diante, empurra com o corpo à frente.
static func wet(f: Dictionary, wade: float) -> Dictionary:
	# Passo alto só avançando e devagar; de lado, de ré ou depressa, o pé vai por dentro da água.
	var ahead := clampf(-f.v.z/maxf(f.v.length(),0.1),0.0,1.0)*(1.0-smoothstep(1.6,3.2,f.v.length()))
	var out := between(f,f.high,ahead*smoothstep(0.08,0.20,wade)*(1.0-smoothstep(0.42,0.65,wade)))
	var deep := smoothstep(0.40,1.0,wade)
	out.rot.x = clampf(out.rot.x-0.07-0.13*deep,-0.45,0.0)
	out.hip.y -= 0.03*deep
	# Sola um palmo acima da água enquanto dá; no fundo, só o bastante para avançar.
	var lift := lerpf(0.17,lerpf(clampf(wade+0.06,0.17,0.40),0.15,smoothstep(0.40,0.65,wade)),maxf(ahead,0.25))
	for foot: Dictionary in out.feet: foot.ankle.y += foot.swing*lift
	return out

## `rate` é a cadência: quantas amostras do banco andam em um passo (corpo.gd).
func sample(m, want: Vector3, rate := 1.0) -> Dictionary:
	if not measured: rate = 1.0 # o banco sintético não tem joelho nem cadência
	var asked := want # o comando; a água muda a velocidade a cada passo sem mudar o comando
	want = m.paced(want)
	# Quem segue um caminho corrige o rumo o tempo todo: só mudança grande recomeça a contagem.
	var steady: bool = asked.distance_to(_course) < 0.9 and asked.is_zero_approx() == _course.is_zero_approx()
	stable_ticks = stable_ticks+1 if steady else 0
	if not steady: _course = asked
	_wander = 40 if steady and asked != previous else maxi(0,_wander-1)
	var now := wanted(m,want)
	var change := now != stance
	var low := change and (now in ["joelho","baixa","baixa_mira"] or stance in ["joelho","baixa","baixa_mira"])
	var rising: bool = low and now=="pe" and want.is_zero_approx()
	stance = now
	frame += 1
	if now=="pulo":
		_leap(m,change)
		change = false
	elif clip>=0 and (rate!=1.0 or clips[clip].name in ["Passo","Mira","Tiro","Agachado","Mira baixa","Vau"]):
		var nominal: float = clips[clip].frames[0].v.length()
		var pace := 1.0
		if clips[clip].name in ["Passo","Mira","Tiro","Agachado","Mira baixa","Vau"]:
			pace = clampf(m.velocity.length()/nominal,0.65 if clips[clip].name=="Vau" else 1.0,1.9 if clips[clip].name=="Vau" else 1.8)
		part += pace*rate-1.0
		if part>=2.0:
			part -= 2.0
			frame += 2
		elif part>=1.0:
			part -= 1.0
			frame += 1
		elif part<0.0:
			part += 1.0
			frame -= 1
	else:
		part = 0.0
	if clip>=0 and clips[clip].has("next") and frame>=clips[clip].frames.size():
		for c in clips.size():
			if clips[c].name==clips[clip].next:
				use(c,4,6)
				break
	# Ajoelhado não procura nada; quem se levanta termina, a não ser que ande.
	var held: bool = clip>=0 and (stance in ["joelho","pulo"] or clips[clip].name=="Levantar") and (asked==previous or stance=="pulo")
	# Voltar à mesma fase de apoio sem reiniciar a mistura no fim do clipe.
	if clip >= 0 and frame >= 120 and clips[clip].has("period"):
		frame -= int(clips[clip].period)
	elif clip >= 0 and frame >= 120:
		match clips[clip].name:
			"Marcha": frame -= 40
			"Corrida": frame -= 34
			"Repouso": frame -= 80
	# clip < 0: acabou de retomar de um gesto e ainda não escolheu nada (índice -1 seria o último clipe)
	if change or clip < 0 or not held and (tick%4 == 0 or previous != asked or frame >= clips[clip].frames.size()-1):
		var start := Time.get_ticks_usec()
		predicted = m.predict(want)
		var v: Vector3 = m.velocity.rotated(Vector3.UP,-m.yaw)
		var best := INF
		# Quem para mirando ou na água já está devagar: assenta na base, sem frear como quem corre.
		var settle: bool = measured and (m.aiming or m.wade>0.08 or clip>=0 and clips[clip].name=="Passo") and v.length()<0.45
		var idle := want.is_zero_approx() and (settle or v.length() < 0.09)
		var end := 152 if clip < 0 or clips[clip].name in ["Marcha","Corrida","Repouso","Passo","Mira","Tiro","Agachado","Mira baixa","Vau"] else 76
		# Com a velocidade e a direção estabilizadas, saímos da janela de
		# transição. Evita reencontrar indefinidamente o fim de um pivô.
		var turning: bool = clip>=0 and clips[clip].name in ["Pivô","Curva"]
		var cruising: bool = measured and stable_ticks>=(14 if turning else 26) and m.velocity.distance_to(want)<(1.55 if turning else 0.35) and not want.is_zero_approx()
		# Quem corrige o rumo não fica na meia-volta depois de já andar para o lado certo.
		var aligned: bool = _wander>0 and v.length()>1.6 and not want.is_zero_approx() and absf(m.velocity.signed_angle_to(want,Vector3.UP))<0.6
		if aligned and turning: cruising = true
		if cruising and clip >= 0 and clips[clip].period == 0:
			end = 0
		if not change and clip >= 0 and frame < end and (not idle or clips[clip].name == "Repouso"):
			# Evita reiniciar a passada durante a transição para um ciclo estável.
			best = cost(clips[clip].frames[frame],v)-0.16
			if steady and fade > 0:
				best -= 0.85
		var pick := -1
		# Meia-volta e curva só quando o comando sai do rumo do corpo.
		var straight: bool = measured and not want.is_zero_approx() and v.length()>0.5 and absf(Vector3.FORWARD.signed_angle_to(want.rotated(Vector3.UP,-m.yaw),Vector3.UP))<0.3 and absf(v.x)<0.5 and v.z<0.0
		var pack: Dictionary = packs.get("levantar" if rising else stance,{})
		if not pack.is_empty():
			var skip := 0
			if stance!="joelho" and not rising:
				if straight or aligned: skip |= TURN
				if cruising: skip |= ONCE
				if idle: skip |= MOVES
			var q := _row(pose if not pose.is_empty() else index[pack.who[0]][2],v,predicted)
			var q0 := q[0]
			var q1 := q[1]
			var q2 := q[2]
			var q3 := q[3]
			var q4 := q[4]
			var q5 := q[5]
			var q6 := q[6]
			var rows: PackedVector4Array = pack.rows
			var who: PackedInt32Array = pack.who
			var flag: PackedInt32Array = pack.flag
			var wary: bool = change and stance in ["agua","mira"] and not feet_v.is_empty()
			var j := -ROW
			for n in who.size():
				j += ROW
				if flag[n]&skip: continue
				var value := q0.distance_squared_to(rows[j])+q4.distance_squared_to(rows[j+4])
				if value>=best: continue
				value += q5.distance_squared_to(rows[j+5])+q1.distance_squared_to(rows[j+1])
				if value>=best: continue
				value += q2.distance_squared_to(rows[j+2])+q3.distance_squared_to(rows[j+3])+q6.distance_squared_to(rows[j+6])
				if wary and value<best:
					# Ao entrar na água ou na mira correndo, o pé que voa tem de continuar voando.
					var entry: Array = index[who[n]]
					var next: Dictionary = clips[entry[0]].frames[entry[1]+1]
					for leg in 2: value += (next.feet[leg].ankle-entry[2].feet[leg].ankle-feet_v[leg]).length_squared()*9.0
				if value<best:
					best = value
					pick = who[n]
		if pick >= 0:
			use(index[pick][0],index[pick][1],10 if low or change and (stance in ["mira","agua"] and v.length()>4.0 or settle) else (9 if rate>1.02 and v.length()>3.0 else 6),low) # pé mais rápido que o do banco: troca mais longa
		usec += Time.get_ticks_usec()-start
		queries += 1
	tick += 1
	previous = asked
	var target: Dictionary = clips[clip].frames[frame]
	if part>0.001 and frame+1<clips[clip].frames.size():
		target = between(target,clips[clip].frames[frame+1],part)
		target.part = part
	if target.has("high"): target = wet(target,m.wade)
	pose = target
	if fade > 0:
		var t := smoothstep(0.0,fade_len+1.0,fade_len+1.0-fade)
		pose = target.duplicate(true)
		for key in ["hip","rot"]:
			pose[key] = source[key].lerp(target[key],t)
		pose.twist = lerp_angle(source.twist,target.twist,t)
		if target.has("girdle"): pose.girdle = source.get("girdle",Vector2.ZERO).lerp(target.girdle,t)
		pose.phase = lerp_angle(source.phase*TAU,target.phase*TAU,t)/TAU
		for i in 2:
			var a: Dictionary = source.feet[i]
			var b: Dictionary = pose.feet[i]
			b.ankle = a.ankle.lerp(b.ankle,t)
			if measured:
				b.knee = a.knee.lerp(b.knee,t)
			b.yaw = lerp_angle(a.yaw,b.yaw,t)
			b.tilt = lerpf(a.tilt,b.tilt,t)
		fade -= 1
	if gap_t < GAP: # muda de altura em um quarto de segundo, sem degrau
		gap_t += 1
		var left := 1.0-smoothstep(0.0,GAP,float(gap_t))
		if fade <= 0: pose = target.duplicate(true)
		pose.hip.y = target.hip.y+gap.y*left
		pose.rot = target.rot+gap_rot*left
	feet_v = []
	if _feet:
		for i in 2: feet_v.append(pose.feet[i].ankle-_feet[i])
	_feet = [pose.feet[0].ankle,pose.feet[1].ankle]
	return pose
