extends RefCounted
# As poses vêm exclusivamente das amostras BVH. Para comparar com A usamos
# trajetórias normalizadas pelo controlador em vez de transladar o modelo pelo BVH.
const Motion = preload("res://scripts/corpo/movimento.gd")
const F := Vector3.FORWARD
const UP := Vector3.UP

static func bake(height: float) -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://dados/cmu.json"))
	var clips := []
	for speed in [Motion.WALK,Motion.RUN]:
		var run: bool = speed == Motion.RUN
		for mirrored in [false,true]:
			clips.append(track(data,"09_01" if run else "35_17","Corrida" if run else "Marcha",speed,speed,0,mirrored,height))
			clips.append(track(data,"104_53","Arrancada",0,speed,0,mirrored,height))
			clips.append(track(data,"16_08","Frenagem",speed,0,0,mirrored,height))
			for angle in [-179.99,-90.0,90.0,179.99]:
				var pivot := absf(angle)>100
				var take := "36_02" if pivot else ("16_51" if (angle>0)!=mirrored else "16_53")
				if pivot and mirrored != (angle>0): continue
				clips.append(track(data,take,"Pivô" if pivot else "Curva",speed,speed,deg_to_rad(angle),mirrored,height))
	clips.append(track(data,"82_08","Repouso",0,0,0,false,height))
	for i in 8:
		clips.append(gait(data,height,F.rotated(UP,i*PI/4),"Mira"))
		clips.append(wading(data,height,F.rotated(UP,i*PI/4),false))
		clips.append(wading(data,height,F.rotated(UP,i*PI/4),true))
	clips.append(low_walk(data,height,F,Motion.SNEAK,"Agachado"))
	for i in 8:
		clips.append(low_walk(data,height,F.rotated(UP,i*PI/4),Motion.SNEAK*0.65,"Mira baixa"))
		clips.append(low_walk(data,height,F.rotated(UP,i*PI/4),Motion.SNEAK,"Mira baixa"))
		clips.append(strafe(data,height,F.rotated(UP,i*PI/4),Motion.WALK) if i in [2,6] else gait(data,height,F.rotated(UP,i*PI/4),"Tiro"))
	for take in ["127_27","127_26"]:
		for run in [false,true]:
			for mirrored in [false,true]:
				clips.append(leap(data,height,take,run,mirrored))
	clips.append(still(data,"23_03d","Ajoelhar",height,"Ajoelhado"))
	clips.append(still(data,"23_03j","Ajoelhado",height))
	clips.append(still(data,"23_03l","Levantar",height,"Repouso"))
	clips.append(gait(data,height,F,"Passo"))
	return clips

## Conjunto de clipes que cada postura pode usar na busca.
const SETS := {"Passo":"passo","Vau":"agua","Tiro":"mira","Pular":"pulo","Mira":"mira","Agachado":"baixa","Mira baixa":"baixa_mira","Ajoelhar":"joelho","Ajoelhado":"joelho","Levantar":"levantar"}

## Postura média de uma tomada curta demais para se repetir: o movimento de quem espera vem de parado.gd.
static func mean(rows: Array) -> Array:
	var out := []
	for i in rows[0].size():
		var sum := 0.0
		for row: Array in rows: sum += row[i]
		out.append(sum/rows.size())
	return out

static func body(row: Array, mirror: bool, height: float, drop: float, stretch := 1.0) -> Dictionary:
	var sign_x := -1.0 if mirror else 1.0
	var feet := []
	for leg in 2:
		var off := 6+5*(1-leg if mirror else leg)
		var side := -1.0 if leg==0 else 1.0
		var pitch := clampf(row[off+4],-1.15,0.48)
		var lift := maxf(row[off+1],absf(sin(pitch))*(0.13 if pitch<0 else 0.05))
		var knee := 16 + (3 if off==11 else 0)
		feet.append({"knee":Vector3(row[knee]*sign_x,row[knee+1],row[knee+2]),
			"ankle":Vector3(row[off]*sign_x,height+lift,row[off+2]*stretch),
			"side":side,"yaw":row[off+3]*sign_x,"tilt":pitch,"down":lift<0.04})
	return {"hip":Vector3(row[0]*sign_x,row[1]-drop,0),"feet":feet,"twist":row[5]*sign_x,
		"girdle":Vector2(row[22]*sign_x,row[23]),
		"rot":Vector3(clampf(row[2]-0.14,-0.45,0.20),row[3]*sign_x,row[4]*sign_x)}

static func track(data: Dictionary, take: String, label: String, initial: float, final: float, angle: float, mirror: bool, height: float) -> Dictionary:
	var rows: Array = data[take].samples
	var m := Motion.new()
	m.velocity = F*initial
	var roots := []
	for n in 196:
		m.advance(F*initial if n < 40 else F.rotated(UP,angle)*final)
		roots.append([m.position,m.yaw,m.velocity.rotated(UP,-m.yaw)])
	var frames := []
	var cyclic: bool = data[take].loop
	var rest := mean(rows) if label=="Repouso" else []
	for n in 159:
		var root: Array = roots[n]
		var path := PackedVector3Array()
		for horizon in Motion.HORIZONS:
			var future: Array = roots[n+horizon]
			path.append((future[0]-root[0]).rotated(UP,-root[1]))
			path.append(F.rotated(UP,future[1]-root[1]))
		# Alinha a região de mudança da tomada ao comando no quadro 40.
		var lead := 17 if label == "Arrancada" else (9 if label=="Frenagem" else 23)
		var sample := n%rows.size() if cyclic else clampi(n-40+lead,0,rows.size()-1)
		var row: Array = rest if label=="Repouso" else rows[sample]
		var f := body(row,mirror,height,0.024 if label=="Repouso" else 0.074,1.14 if take=="09_01" else 1.0)
		if cyclic and label!="Repouso": # giro medido no mundo, e não em relação à própria bacia
			f.twist += row[24]*(-1.0 if mirror else 1.0)
			f.rot.y += row[24]*(-1.0 if mirror else 1.0)
		f.merge({"phase":float(sample)/rows.size()+(0.5 if mirror else 0.0),"v":root[2],"path":path,"sample":sample})
		frames.append(f)
	return {"name":label,"frames":frames,"take":take,"mirror":mirror,"period":rows.size() if cyclic else 0}



# Agachado: 136_09 para a frente e de lado, 136_12 de ré. Como em aim_walk, o passo
# horizontal segue a velocidade do jogo; altura do pé, joelhos, quadril e tronco são da tomada.
static func low_walk(data: Dictionary, height: float, dir: Vector3, speed: float, label: String) -> Dictionary:
	var take := "136_12" if dir.z>0.5 else "136_09"
	var rows: Array = data[take].samples
	var count := rows.size()
	var lateral := absf(dir.x)
	var half := lerpf(11.0,9.0,lateral)
	var frames := []
	for n in 159:
		var sample := n%count
		var f := body(rows[sample],false,height,LOW)
		f.rot.x = clampf(rows[sample][2]+0.20,-0.45,0.0)
		var path := PackedVector3Array()
		for horizon in Motion.HORIZONS:
			path.append(dir*speed*horizon/60.0)
			path.append(F)
		for i in 2:
			var foot: Dictionary = f.feet[i]
			var dt := posmod(sample-(count/2 if i==0 else 0)+count/2,count)-count/2
			var distance := -dt*speed/60.0
			if absf(dt)>half:
				var u := (posmod(dt,count)-half)/(count-2.0*half)
				distance = (-half-(count-2.0*half)*u+count*smoothstep(0,1,u))*speed/60.0
			var air := smoothstep(half,half+6,absf(dt))
			foot.ankle = Vector3(foot.side*lerpf(0.13,0.20,lateral),height,foot.side*0.05)+dir*distance+UP*air*(0.45*(foot.ankle.y-height)+0.035)
			foot.tilt *= air*0.6
			foot.yaw = -foot.side*0.12-dir.x*0.12
			foot.knee = Vector3(foot.side*0.19,foot.knee.y,-0.36)+dir*distance*0.35
			foot.down = absf(dt)<=half
		f.merge({"phase":float(sample)/count,"v":dir*speed,"path":path,"sample":sample})
		frames.append(f)
	return {"name":label,"frames":frames,"take":take,"mirror":false,"period":count}

## Quanto o quadril desce andando agachado: o mesmo do jogo, para caber atrás da mesma cobertura.
const LOW := 0.325

# Descer ao joelho, ficar e levantar (23_03). `next` é o clipe que vem quando este acaba.
static func still(data: Dictionary, take: String, label: String, height: float, next := "") -> Dictionary:
	var rows: Array = data[take].samples
	var cyclic: bool = data[take].loop
	var path := PackedVector3Array()
	for i in 3: path.append_array([Vector3.ZERO,F])
	var frames := []
	var rest := mean(rows)
	for n in (159 if cyclic else rows.size()):
		var row: Array = rest if cyclic else rows[n]
		var f := body(row,false,height,0.024)
		f.hip.y = row[1]*0.93-0.024
		f.rot = Vector3(clampf((row[2]+0.14)*0.6,-0.32,0.0),row[3]*0.35,row[4]*0.35)
		# o joelho que desce segue a tomada; o pé de trás fica na ponta
		f.feet[1].yaw = clampf(f.feet[1].yaw,-0.2,0.2)
		var grounded := smoothstep(0.24,0.38,-f.hip.y) # a ponta da bota do Líder encosta no chão
		f.feet[1].tilt = lerpf(f.feet[1].tilt,-0.95,grounded)
		f.feet[1].ankle.y = lerpf(f.feet[1].ankle.y,height+0.03,grounded)
		f.merge({"phase":0.0,"v":Vector3.ZERO,"path":path,"sample":n%rows.size()})
		frames.append(f)
	var clip := {"name":label,"frames":frames,"take":take,"mirror":false,"period":rows.size() if cyclic else 0}
	if next!="": clip["next"] = next
	return clip

# Atirando a 3,4 m/s com o corpo virado para o alvo. De lado, o passo de defesa do basquete
# (102_27): os dois pés batem juntos e o corpo voa entre um apoio e outro, sem cruzar as pernas.
# Para a frente, o trote 35_17; de ré, 06_07. O passo horizontal segue a velocidade do jogo.
static func strafe(data: Dictionary, height: float, dir: Vector3, speed: float) -> Dictionary:
	var slide := absf(dir.x) > 0.9
	var take := "102_27" if slide else ("06_07" if dir.z > 0.3 else "35_17")
	var mirror := slide and dir.x < 0
	var rows: Array = data[take].samples
	var count := rows.size()
	# meio do apoio de cada pé, em amostras, e meia duração do apoio
	var center: Array = [3,3] if slide else ([14,0] if take=="06_07" else [11,31])
	var half := 4.0 if slide else (5.0 if take=="06_07" else 6.0)
	var frames := []
	for n in 159:
		var sample := n%count
		var row: Array = rows[sample]
		var f := body(row,mirror,height,0.165 if slide else 0.115+0.02*absf(dir.x))
		f.rot = Vector3(clampf(row[2]+(0.36 if slide else 0.0),-0.30,0.0),f.rot.y*0.5,f.rot.z*0.7)
		f.twist *= 0.4
		if slide: f.hip.y = row[1]*0.45-0.170 # atirando, os joelhos seguram o balanço da cabeça
		var path := PackedVector3Array()
		for horizon in Motion.HORIZONS:
			path.append(dir*speed*horizon/60.0)
			path.append(F)
		for i in 2:
			var foot: Dictionary = f.feet[i]
			var dt := posmod(sample-int(center[i])+count/2,count)-count/2
			var distance := -dt*speed/60.0
			if absf(dt)>half:
				var u := (posmod(dt,count)-half)/(count-2.0*half)
				distance = (-half-(count-2.0*half)*u+count*smoothstep(0,1,u))*speed/60.0
			var air := smoothstep(half,half+4,absf(dt))
			var base := Vector3(foot.side*(0.29 if slide else lerpf(0.10,0.19,absf(dir.x))),height,foot.side*(0.10 if slide else 0.03))
			var rise := maxf(0.0,foot.ankle.y-height)
			foot.ankle = base+dir*distance+UP*air*((0.9 if slide else 0.75)*rise+0.02)
			foot.tilt *= air*0.7
			foot.yaw = -foot.side*(0.30 if slide else 0.10)-dir.x*0.10
			foot.knee = Vector3(foot.side*(0.26 if slide else 0.15),foot.knee.y,-0.30)+dir*distance*0.45
			foot.down = absf(dt)<=half
		f.merge({"phase":float(sample)/count,"v":dir*speed,"path":path,"sample":sample})
		frames.append(f)
	return {"name":"Tiro","frames":frames,"take":take,"mirror":mirror,"period":count}

# Salto por cima de obstáculo (127_26 e 127_27). O arco do corpo é o da gravidade do jogo; a pose
# é guardada em relação a ele, então pés e quadril ficam na altura em que foram capturados.
static func leap(data: Dictionary, height: float, take: String, run: bool, mirror: bool) -> Dictionary:
	var high := take=="127_26"
	var rows: Array = data[take+("c" if run else "m")].samples
	var speed := Motion.RUN if run else Motion.WALK
	var prep: int = Motion.PREP[run]
	var air: int = Motion.AIR[high]
	var land: int = Motion.LAND[run]
	var push := 0 if mirror else 1 # pé do impulso; o outro pousa
	var path := PackedVector3Array()
	for horizon in Motion.HORIZONS:
		path.append(F*speed*horizon/60.0)
		path.append(F)
	var frames := []
	for n in rows.size():
		var f := body(rows[n],mirror,height,0.074)
		var up := Motion.arc(high,n-prep+1) if n>=prep and n<prep+air else 0.0
		f.hip.y -= up
		f.air = up>0.0
		f.sharp = true # o quadril acompanha o arco sem atraso
		for foot: Dictionary in f.feet:
			foot.ankle.y -= up
			foot.down = false
		frames.append(f)
	var step := speed/60.0
	# Apoios presos ao chão: o impulso inteiro e o começo do pouso.
	var stay := mini(land,int(0.84/step))
	var kick: Dictionary = frames[prep-1].feet[push]
	var out: float = minf(0.42,prep*step*0.5)-kick.ankle.z
	var touch: Dictionary = frames[prep+air].feet[1-push]
	var reach: float = -minf(0.40,stay*step*0.5)-touch.ankle.z
	var off: float = touch.ankle.y-height
	for n in frames.size():
		var a: Dictionary = frames[n].feet[push]
		var b: Dictionary = frames[n].feet[1-push]
		if n<prep:
			a.ankle.z = minf(0.42,prep*step*0.5)-(prep-1-n)*step
			a.ankle.y = height
			a.down = true
		else:
			a.ankle.z += out*(1.0-smoothstep(0,12,n-prep+1))
		var k := n-prep-air
		if k<0:
			b.ankle.z += reach*smoothstep(-14,0,k)
			b.ankle.y -= off*smoothstep(-10,0,k)
		elif k<stay:
			b.ankle.z = -minf(0.40,stay*step*0.5)+k*step
			b.ankle.y = height
			b.tilt *= 0.3
			b.down = true
		else:
			b.ankle.z = maxf(b.ankle.z,-minf(0.40,stay*step*0.5)+stay*step)
		for foot: Dictionary in frames[n].feet:
			if not frames[n].air: foot.ankle.y = maxf(foot.ankle.y,height)
		frames[n].merge({"phase":0.0,"v":F*speed,"path":path,"sample":n})
	return {"name":"Pular","frames":frames,"take":take,"mirror":mirror,"period":0,"fast":run,"high":high}

const SOLE := Vector3(0,-0.131,-0.035) # o mesmo de apoio.gd
# Passada de quem anda com a arma apontada. Dos vídeos de tiro em movimento (seção 09 do diário):
# joelhos dobrados e cabeça nivelada, calcanhar que assenta e rola até a ponta, um pé na linha
# do outro e, de lado, perna que cruza pela frente com os pés virados para onde se vai.
const GAITS := {
	# Ronda: andar comum, ereto, com o fuzil baixo. Ciclo de 0,77 s a 1,9 m/s.
	"Passo": {"half":12.0,"lane":0.070,"drop":0.078,"bob":0.80,"strike":0.27,"push":-0.40,"lift":0.60},
	"Mira": {"half":11.0,"lane":0.055,"drop":0.100,"bob":0.40,"strike":0.28,"push":-0.40,"lift":0.60},
	"Tiro": {"half":6.0,"lane":0.055,"drop":0.130,"bob":0.40,"strike":0.10,"push":-0.40,"lift":0.80},
	"Vau": {"half":13.0,"lane":0.095,"drop":0.085,"bob":1.0,"strike":0.10,"push":-0.35,"lift":1.0},
	"Vau rapido": {"half":7.0,"lane":0.085,"drop":0.120,"bob":0.6,"strike":0.05,"push":-0.40,"lift":0.62}}

static func gait(data: Dictionary, height: float, dir: Vector3, label: String, source := "", fast := false) -> Dictionary:
	var g: Dictionary = GAITS["Vau rapido" if fast else label]
	var speed: float = {"Passo":Motion.STROLL,"Mira":Motion.AIM,"Tiro":Motion.WALK,"Vau":Motion.WADE_FAST if fast else Motion.WADE}[label]
	# rumo das pernas: para trás elas andam de ré, em vez de dar as costas ao alvo
	var turn := atan2(-dir.x,-dir.z)
	var back := absf(turn)>1.9
	if back: turn = wrapf(turn+PI,-PI,PI)
	var take := source if source!="" else ("16_15" if label in ["Mira","Passo"] else ("06_07" if back else "35_17"))
	var rows: Array = data[take].samples
	var beats := 30 if fast else (46 if label=="Passo" else rows.size())
	if beats!=rows.size(): # a mesma passada na cadência de quem corre na água, ou de quem faz ronda
		var quick := []
		for n in beats:
			var at := n*rows.size()/float(beats)
			var a: Array = rows[int(at)]
			var b: Array = rows[(int(at)+1)%rows.size()]
			var mixed := []
			for k in a.size(): mixed.append(lerpf(a[k],b[k],at-int(at)))
			quick.append(mixed)
		rows = quick
	var count := rows.size()
	var center: Array = {"16_15":[count/2,0],"35_17":[11,31],"06_07":[14,0]}.get(take,[count/2,0])
	var half: float = g.half*count/{"Passo":46.0,"Mira":44.0,"Tiro":40.0,"Vau":30.0 if fast else 44.0}[label]
	var across := Vector3.RIGHT.rotated(UP,turn)
	var strike: float = -g.strike if back else g.strike
	var push: float = -g.push*0.55 if back else g.push
	var frames := []
	for n in 159:
		var sample := n%count
		var row: Array = rows[sample]
		var f := body(row,false,height,g.drop)
		f.hip.y = row[1]*g.bob-g.drop
		f.hip.x *= 0.35 if label!="Vau" else 1.2
		f.rot = Vector3(clampf(f.rot.x,-0.30,0.05),f.rot.y*(0.35 if label not in ["Vau","Passo"] else 1.0),f.rot.z*0.5)
		f.twist = (f.twist+row[24])*0.9+turn*0.42
		var path := PackedVector3Array()
		for horizon in Motion.HORIZONS:
			path.append(dir*speed*horizon/60.0)
			path.append(F)
		for i in 2:
			var foot: Dictionary = f.feet[i]
			var dt := posmod(sample-int(center[i])+count/2,count)-count/2
			var distance := -dt*speed/60.0
			var tilt := 0.0
			var u := 0.0
			var planted := absf(dt)<=half
			if planted:
				var s := dt/half
				tilt = strike*(1.0-smoothstep(-1.0,-0.45,s))+push*smoothstep(0.25,1.0,s)
			else:
				u = (posmod(dt,count)-half)/(count-2.0*half)
				distance = (-half-(count-2.0*half)*u+count*smoothstep(0,1,u))*speed/60.0
				tilt = lerpf(push,strike,smoothstep(0.05,0.95 if label!="Vau" else 0.50,u))
			var rise := maxf(0.0,foot.ankle.y-height)
			foot.yaw = clampf(turn*0.62,-0.95,0.95)-foot.side*0.08
			foot.tilt = tilt
			# altura do meio da sola quando o pé gira sobre o calcanhar ou sobre a ponta
			foot.roll = 0.095*absf(sin(tilt))
			var spin := Basis(UP,foot.yaw)
			var flat: Vector3 = across*foot.side*(g.lane+0.045*sin(u*PI))+dir*distance
			var ground: Vector3 = flat+spin*Vector3(SOLE.x,0,SOLE.z)
			foot.ankle = ground+UP*(height-0.131+foot.roll+(sin(u*PI)*(g.lift*rise+0.030) if label!="Vau" else 0.0))-spin*Basis(Vector3.RIGHT,tilt)*SOLE
			foot.knee = across*foot.side*0.12+Vector3(0,foot.knee.y,0)+F.rotated(UP,foot.yaw)*0.32+dir*distance*0.40
			foot.down = planted
			foot.swing = pow(sin(u*PI),2.0) # no rio, quem diz a altura é a água
		f.merge({"phase":float(sample)/count,"v":dir*speed,"path":path,"sample":sample})
		frames.append(f)
	return {"name":label,"frames":frames,"take":take,"mirror":false,"period":count}

# Rio a pé: no raso o pé sai da água (marcha 138_01); no fundo ele empurra a água (136_20).
# Cada quadro leva as duas passadas; a profundidade mistura (Search.wet).
static func wading(data: Dictionary, height: float, dir: Vector3, fast: bool) -> Dictionary:
	var clip := gait(data,height,dir,"Vau","136_20",fast)
	var high := gait(data,height,dir,"Vau","138_01",fast)
	for n in clip.frames.size(): clip.frames[n]["high"] = high.frames[n]
	return clip
