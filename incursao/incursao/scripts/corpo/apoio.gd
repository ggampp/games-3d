extends RefCounted
# Centro da sola no quadro do tornozelo. O teste mede o osso após a IK.
const SOLE := Vector3(0,-0.131,-0.035)
var last := [Vector3.ZERO,Vector3.ZERO]
var release := [Vector3.ZERO,Vector3.ZERO]
var age := [10,10]
var contact := [false,false]

var mix := 0.0
var flex := 0.0
var balance := 0.0
var drive := 0.0
var torso_rotation := Vector3.ZERO
var initialized := false
var outgoing := [Vector3.ZERO,Vector3.ZERO]
var last_offset := [Vector3.ZERO,Vector3.ZERO]
var previous_feet := [Vector3.ZERO,Vector3.ZERO]
var velocity := [Vector3.ZERO,Vector3.ZERO]
var residual := [Vector3.ZERO,Vector3.ZERO]
var was_blending := false
var blend_step := 6
var anchored := [false,false]
const STILL := ["Passo","Repouso","Mira","Agachado","Mira baixa","Ajoelhar","Ajoelhado","Levantar","Tiro","Pular","Vau"]
var giro := preload("res://scripts/corpo/giro.gd").new()
var air := [0.0,0.0] ## altura do pé que estava no ar quando ele começou a andar
var early := [false,false] ## tirou o pé do chão antes do clipe, por falta de perna
var moving_from := "" ## clipe diferente do atual que veio antes
var came := "" ## clipe do passo anterior
var turned := [0.0,0.0] ## giro do pé que sobrou de quando estava parado

static func sole(foot: Dictionary) -> Vector3:
	return foot.ankle + Basis(Vector3.UP,foot.yaw)*Basis(Vector3.RIGHT,foot.tilt)*SOLE

func apply(raw: Dictionary, clip: Dictionary, motion, blending: bool) -> Dictionary:
	var pose := raw.duplicate(true)
	var bend := 0.0
	var trailing := 0.0
	var cyclic: bool = clip.name in ["Marcha","Corrida"]
	var nominal := 6.1 if clip.name=="Corrida" else 3.4
	# Perna do Líder, 0,80 m úteis; quadril a 0,937 m mais o deslocamento da pose.
	var tall: float = 0.937+raw.hip.y-0.131
	var low_reach := clampf(sqrt(maxf(0.0,0.64-tall*tall)),0.40,0.55)
	# Do joelho direto para a corrida: empurra com o esquerdo e o direito sai do chão.
	if came in ["Ajoelhar","Ajoelhado"] and clip.name not in ["Ajoelhar","Ajoelhado","Levantar","Agachado","Mira baixa"]:
		early[1] = true
		age[1] = 0
	if came != clip.name: moving_from = came
	came = clip.name
	var steady: bool = cyclic and not blending and absf(motion.velocity.length()-nominal)<0.35
	mix = move_toward(mix,1.0 if steady else 0.0,0.15)
	if blending and not was_blending:
		blend_step = 0
		outgoing = last_offset.duplicate()
		residual = velocity.duplicate()
	was_blending = blending
	blend_step = mini(6,blend_step+1)
	var flying: bool = raw.get("air",false)
	var root := Transform3D(Basis(Vector3.UP,motion.yaw),motion.position)
	for i in 2:
		var f: Dictionary = pose.feet[i]
		# Dissipa a velocidade do pé que estava no ar em vez de congelar o
		# quadro de saída até a interpolação do novo clipe ganhar peso.
		var raw_ankle: Vector3 = f.ankle
		if not giro.active:
			turned[i] *= 0.92 if f.down and contact[i] else 0.80
		f.yaw += turned[i]
		var planted: bool = f.down and raw_ankle.y < 0.171
		if not planted: early[i] = false
		elif early[i] and age[i]>=9: early[i] = false # já deu o passo: pode pisar de novo
		elif early[i]: planted = false
		if blend_step<6 and not planted:
			var inertia: Vector3 = residual[i].limit_length(0.15)*[0,0.63,0.84,0.73,0.43,0.14][blend_step]
			f.ankle += inertia
			if not flying: f.ankle.y = maxf(0.131,f.ankle.y)
		velocity[i] = raw_ankle-previous_feet[i]
		previous_feet[i] = raw_ankle
		var world: Vector3 = root*sole(f)
		var offset := Vector3.ZERO
		if cyclic:
			# Fase de apoio central obtida da passagem do tornozelo sob o quadril.
			var leg := 1-i if clip.mirror else i
			var center: int = [11,31][leg] if clip.name=="Marcha" else [26,9][leg]
			var period: int = clip.period
			var dt := posmod(int(raw.sample)-center+period/2,period)-period/2
			var mid := sole(clip.frames[center].feet[i])
			# Filtra a correção no tempo do clipe, sem atraso por acumulação. Com outra cadência,
			# a pose cai entre duas amostras e a correção também.
			var between: float = raw.get("part",0.0)
			for j in range(-4,5 if between==0.0 else 6):
				var sample := posmod(int(raw.sample)+j,period)
				var delta := dt+j
				var goal := Vector3(mid.x,0,mid.z+delta*nominal/60.0)
				var shift := goal-sole(clip.frames[sample].feet[i])
				shift.y = 0
				var weight := 1.0-smoothstep(5,14,absf(delta))
				var bell := [0,1,8,28,56,70,56,28,8,1,0]
				var kernel: float = lerpf(bell[j+5] if j<5 else 0,bell[j+4],between)/256.0
				offset += shift.limit_length(0.142 if clip.name=="Corrida" else 0.21)*weight*mix*kernel
		# O clipe que sai pode ter uma correção de passada ainda em voo.
		# Dissipa junto com a pose, sem perder o deslocamento em um quadro.
		offset = outgoing[i].lerp(offset,smoothstep(0,6,blend_step))
		last_offset[i] = offset
		# A âncora pertence ao contato, não ao clipe. Preserva a soma das
		# correções anteriores inclusive ao passar de um ciclo à frenagem.
		var proposed := world + root.basis*offset
		if planted and contact[i] and (not steady or mix<1.0 or anchored[i] or age[i]<10):
			anchored[i] = true
			var diff: Vector3 = last[i]-proposed
			diff.y = 0
			var local: Vector3 = f.ankle+offset+root.basis.inverse()*diff
			var base := Vector3(f.side*0.09,local.y,0)
			var limit := 0.47 if clip.name in ["Frenagem","Arrancada"] else 0.44
			if clip.name in ["Agachado","Mira baixa"]: limit = low_reach
			elif clip.name in ["Passo","Mira","Tiro","Pular","Vau"]: limit = 0.58
			var safe := base+(local-base).limit_length(limit)
			if clip.name!="Repouso": safe.x = f.side*maxf(minf(-0.07,f.ankle.x*f.side),safe.x*f.side)
			# Passou do que a perna alcança: tira o pé do chão em vez de arrastar. Ele sai de onde está.
			if safe.distance_to(local)>(0.004 if clip.name in ["Passo","Mira","Tiro","Agachado","Mira baixa","Vau"] else (0.03 if clip.name in ["Repouso","Pivô","Curva","Arrancada"] else INF)):
				early[i] = true
				safe = local
			release[i] = root.basis*(safe-f.ankle-offset)
			age[i] = 0
		else:
			anchored[i] = false
			age[i] = mini(10,age[i]+1)
		var correction: Vector3 = release[i]*(1.0-smoothstep(0,10,age[i]))
		# Assenta a sola gradualmente na zona baixa sem saltar no limiar de contato.
		var lift: float = f.ankle.y-0.131
		var close := 0.0 if flying else 1.0-smoothstep(0.01,0.125,lift)
		# Nas passadas planejadas (Banco.gait) a altura do pé no ar já está certa.
		if planted or not f.has("roll") or blending: f.ankle.y -= maxf(0.0,sole(f).y-f.get("roll",0.0))*close
		f.support = close
		contact[i] = planted
		last[i] = proposed + correction
		if clip.name in ["Passo","Agachado","Mira baixa","Tiro","Pular","Mira","Vau"] or clip.name=="Repouso" and moving_from in ["Passo","Mira","Tiro","Vau"]: f.heel = planted and anchored[i]
		f.ankle += offset+root.basis.inverse()*correction
		if not giro.active:
			air[i] *= 0.62
			if early[i]: air[i] += 0.028*(1.0-smoothstep(4,10,age[i]))
			f.ankle.y += air[i]
		if not cyclic and clip.name not in STILL:
			bend = maxf(bend,(0.12 if clip.name=="Frenagem" else 0.075)*close)
			if clip.name in ["Frenagem","Arrancada"]:
				# Transfere o peso ao pé de trás antes de atingir a extensão da perna.
				trailing = maxf(trailing,smoothstep(0.12,0.37,f.ankle.z)*close)
	flex = lerpf(flex,bend,0.22)
	drive = lerpf(drive,trailing,0.44)
	balance = lerpf(balance,drive,0.34)
	pose.hip.z += 0.040*balance
	pose.hip.y -= flex+0.045*balance
	torso_rotation = torso_rotation.lerp(pose.rot,0.42) if initialized else pose.rot
	pose.rot = torso_rotation
	initialized = true
	if giro.apply(pose,raw.feet,clip,motion,blending,self):
		for i in 2:
			var f: Dictionary = pose.feet[i]
			turned[i] = wrapf(f.yaw-raw.feet[i].yaw,-PI,PI)
			last[i] = root*sole(f)
			# Interrompido no meio do passo, o pé desce onde está.
			contact[i] = true
			anchored[i] = true
			air[i] = giro.rise if giro.foot==i else 0.0
			release[i] = root.basis*(f.ankle-raw.feet[i].ankle)
			release[i].y = 0
			age[i] = 0
			last_offset[i] = Vector3.ZERO
	pose.twist += giro.twist()
	return pose

