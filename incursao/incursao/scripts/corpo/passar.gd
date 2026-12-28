extends RefCounted
## Passar por cima com as mãos: obstáculo na cintura (uma mão no topo) e muro alto (escalada).
## Não há captura desses gestos na CMU. São montados por contatos: a mão fica presa no topo e o
## pé na parede ou no chão, e o resto do corpo é resolvido a partir deles. As pernas da passagem
## seguem a 127_26 (a da frente estende, a de trás recolhe) e a 01_13 (uma perna de cada vez).
## Os braços seguem quatro vídeos de parkour (seção 12 do diário): apoio reto com o ombro passando
## por cima da mão, o outro aberto de contrapeso; no muro, cotovelos para baixo ao puxar, para trás
## ao virar o peito por cima, e braços esticados ao lado do quadril antes de a perna subir.
## Coordenadas dos quadros-chave: x para a direita, y para cima, s para a frente, com a origem
## no chão, no meio do obstáculo.
const WAIST := 1.20 ## até aqui, passa com uma mão
const TALLEST := 2.15 ## mais alto que isto, não alcança o topo
const THICK := 0.56
const THIN := 0.12 ## meia espessura do muro em que os gestos foram desenhados; o que passa disso alonga a travessia
const WRIST := 1.50 ## o pulso não dobra mais que isto, em rad
const KNUCKLE := 0.10 ## do pulso à base dos dedos
enum { SH_L, SH_R, HIP_L, HIP_R, HEAD, EL_L, EL_R, HA_L, HA_R, KN_L, KN_R, AN_L, AN_R }

var climbing := false
var tick := 0
var ticks := 0
var frame := Transform3D.IDENTITY ## chão no meio do obstáculo, -Z no rumo da passagem
var moved := Transform3D.IDENTITY ## da raiz antiga para a nova, no primeiro passo
var placed := Transform3D.IDENTITY ## raiz que o controlador aplicou neste passo
var leave := 3.0 ## velocidade ao terminar
var top := 1.0
var half := 0.1
var z := 1.0 ## pernas em relação às do Líder
var sole := 0.131 ## tornozelo de quem pisa
var arm := 0.0 ## braço e tronco: metros a mais que os do Líder
var trunk := 0.0
var _keys: Array[Dictionary] = []
var _launch := {}
var _bodies: Array[PackedVector3Array] = []
var _soles: Array = [] ## giro e inclinação de cada pé, por passo
var _grip: Array = [] ## quanto cada mão está espalmada no topo
var _flat := 0.0 ## quanto o fuzil das costas está deitado
var _palm: Array = [] ## rumo da mão apoiada, por passo, e quanto o calcanhar dela levantou
var _lift: Array = [] ## quanto cada ombro sobe ou avança com o esforço

## Distância do meio do obstáculo em que o gesto começa.
static func reach(height: float, thick: float, speed: float) -> float:
	if height > WAIST: return thick + 0.62 + speed * 10.0 / 60.0
	return 0.70 + maxf(0.0, thick - THIN) + speed * 16.0 * pace(speed) / 60.0

static func pace(speed: float) -> float:
	return clampf(3.4 / maxf(speed, 0.1), 0.88, 1.15)

static func can(height: float, thick: float) -> bool:
	return height <= TALLEST and thick <= THICK

func _init(at: Transform3D, height: float, thick: float, far: float, speed: float, drop: float, build := {}):
	z = build.get("leg", 1.0)
	sole = build.get("ankle", 0.131)
	arm = build.get("arm", 0.0)
	trunk = build.get("trunk", 0.0)
	frame = at
	top = height
	half = thick
	climbing = height > WAIST
	if climbing: _climb(far, speed, drop)
	else: _vault(far, speed, drop)
	ticks = int(_keys[-1].t)

func _key(t: float, hip: Vector3, up: Vector3, fl: Vector3, fr: Vector3, tl: float, tr: float, kl := Vector3(-0.25, 0.3, 1.0), kr := Vector3(0.25, 0.3, 1.0)):
	_keys.append({"t": t, "hip": hip, "up": up.normalized(), "fl": fl, "fr": fr, "tl": tl, "tr": tr, "kl": kl, "kr": kr, "gun": Vector3(-0.38, 0.42, 0.82)})
	_arm("l", Vector3(-0.27, -0.27, 0.20), Vector3(-0.4, -1.0, -0.4))
	_arm("r", Vector3(0.16, -0.24, 0.24), Vector3(0.5, -1.0, -0.5))

## Braço solto no último quadro-chave: mão em relação ao meio dos ombros, e para onde vai o cotovelo.
func _arm(side: String, hand: Vector3, elbow: Vector3):
	var k: Dictionary = _keys[-1]
	k["h" + side] = k.hip + k.up * (0.50 + trunk) + hand * (1.0 + arm / 0.53)
	k["g" + side] = 0.0
	k["e" + side] = elbow.normalized()

## Mão apoiada em um ponto do obstáculo.
func _hold(side: String, at: Vector3, elbow: Vector3, firm := 1.0):
	_keys[-1]["h" + side] = at
	_keys[-1]["g" + side] = firm
	_keys[-1]["e" + side] = elbow.normalized()

## Uma mão no topo, pernas pelo lado direito, fuzil na mão direita.
func _vault(far: float, speed: float, g: float):
	var h := top
	var w := half
	var q := pace(speed)
	var s0 := -far
	var over := arm - trunk * 0.8 # ombro em cima da mão com o braço reto
	var x := maxf(0.0, w - THIN) # caixa ou sacos de areia: mais fundo que um muro
	var hand := Vector3(-0.26, h + 0.035, -0.6 * x)
	var near := func(s: float) -> float: return maxf(s, s0) if s0 > s else s
	_key(0, Vector3(0, 0.88 * z, s0), Vector3(0, 1, 0.16), Vector3(-0.09, sole, near.call(-1.02 - x)), Vector3(0.10, 0.27, s0 - 0.42), 0.0, -0.8)
	# a esquerda larga a arma e vai à frente, procurando o topo; a direita leva o fuzil para o lado
	_key(8 * q, Vector3(0, 0.85 * z, lerpf(s0, -0.72 - x, 0.52)), Vector3(-0.03, 1, 0.22), Vector3(-0.09, sole, near.call(-1.02 - x)), Vector3(0.13, 0.40, near.call(-1.32 - x)), 0.0, -0.6)
	_arm("l", Vector3(-0.20, -0.12, 0.40), Vector3(-0.5, -1.0, -0.2))
	_arm("r", Vector3(0.26, -0.24, 0.24), Vector3(0.8, -0.8, -0.5))
	_key(16 * q + 4 * x, Vector3(0.01, maxf(0.93 * z, h * 0.55 + 0.42 * z), -0.70 - 0.8 * x), Vector3(-0.16, 1, 0.40), Vector3(-0.09, 0.20 + 0.3 * x, -0.98 - x), Vector3(0.28, h * 0.80 + 0.22 + 0.35 * x, -0.58 - x), -0.7, 0.15)
	_hold("l", hand, Vector3(-0.7, -0.5, -0.6))
	_arm("r", Vector3(0.36, -0.20, 0.24), Vector3(1.0, -0.4, -0.5))
	# ombro em cima da mão, braço reto; o da arma abre, de contrapeso
	_key(24 * q + 12 * x, Vector3(0.10, h + 0.25 + over, -0.30 - 0.6 * x), Vector3(-0.36, 0.80, 0.52), Vector3(0.12, h * 0.60 + 0.16 + 0.5 * x, -0.62 - x), Vector3(0.42, h + 0.26, 0.20 - 0.3 * x), -0.8, 0.15, Vector3(0.2, 0.5, 1), Vector3(0.5, 0.6, 1))
	_hold("l", hand, Vector3(-0.8, -0.2, -0.7))
	_arm("r", Vector3(0.45, -0.12, 0.24), Vector3(1.0, 0.0, -0.6))
	_keys[-1].gun = Vector3(0.05, 0.55, 0.83)
	_key(31 * q + 24 * x, Vector3(0.13, h + 0.25 + over, 0.04), Vector3(-0.34, 0.86, 0.36), Vector3(0.32, h + 0.25, -0.04), Vector3(0.36, h + 0.14, w + 0.48), -0.5, 0.15, Vector3(0.5, 0.7, 1), Vector3(0.4, 0.5, 1))
	_hold("l", hand, Vector3(-0.8, -0.1, -0.8))
	_arm("r", Vector3(0.45, -0.12, 0.24), Vector3(1.0, 0.0, -0.6))
	_keys[-1].gun = Vector3(0.05, 0.55, 0.83)
	# empurra e solta: o braço passa ao lado do quadril, aberto, e volta para a arma
	_key(38 * q + 34 * x, Vector3(0.09, h * 0.60 + 0.52 * z + g * 0.4, 0.42 + x), Vector3(-0.20, 0.97, 0.30), Vector3(0.26, h + 0.17, w + 0.26), Vector3(0.17, h * 0.45 + 0.05 + g * 0.6, w + 0.74), -0.3, 0.10, Vector3(0.3, 0.6, 1), Vector3(0.2, 0.3, 1))
	_arm("l", Vector3(-0.41, -0.43, -0.08), Vector3(-0.8, 0.0, -1.0))
	_arm("r", Vector3(0.38, -0.18, 0.24), Vector3(1.0, -0.4, -0.5))
	_key(45 * q + 36 * x, Vector3(0.03, 0.84 * z + g, 0.82 + x), Vector3(-0.05, 1, 0.26), Vector3(0.02, 0.44 + g, w + 0.52), Vector3(0.10, sole + g, 1.02 + x), -0.5, 0.0)
	_arm("l", Vector3(-0.40, -0.26, 0.14), Vector3(-0.9, -0.5, -0.6))
	_arm("r", Vector3(0.26, -0.23, 0.24), Vector3(0.8, -0.8, -0.5))
	_key(55 * q + 36 * x, Vector3(0, 0.87 * z + g, 1.38 + x), Vector3(0, 1, 0.16), Vector3(-0.09, 0.27 + g, 1.62 + x), Vector3(0.10, 0.16 + g, 1.04 + x), -0.1, -0.35)
	_arm("l", Vector3(-0.14, -0.26, 0.34), Vector3(-0.7, -1.0, -0.2))
	leave = 0.56 / (10.0 * q) * 60.0

## Escalada: impulso, mãos no topo, pé na parede, puxa, vira o peito, estica os braços, uma perna
## de cada vez por cima, empurra com a mão e cai.
func _climb(far: float, speed: float, g: float):
	var h := top
	var face := -half
	var back := half
	# o quadril fica onde o tronco e o braço dele o põem: pendurado, com o peito no topo e empurrando
	var chest := -trunk * 0.93
	var push := arm - trunk * 0.85
	var big := clampf((z - 1.0) * 9.0, 0.0, 1.0) # coxa comprida: o joelho passa mais aberto
	var hang := maxf(0.86 * z, h - 0.95 - trunk - arm)
	var hl := Vector3(-0.24, h + 0.030, face + 0.10)
	var hr := Vector3(0.24, h + 0.030, face + 0.10)
	var s0 := -far
	var foot := face - 0.60
	var t0 := 12.0
	_key(0, Vector3(0, 0.88 * z, s0), Vector3(0, 1, 0.14), Vector3(-0.10, sole, maxf(foot, s0 - 0.1)), Vector3(0.11, 0.24, s0 - 0.36), 0.0, -0.7)
	_key(t0, Vector3(0, 0.76 * z, face - 0.52), Vector3(0, 1, 0.10), Vector3(-0.10, sole, maxf(foot, s0 - 0.1)), Vector3(0.14, sole, face - 0.42), 0.0, 0.0)
	_arm("l", Vector3(-0.22, -0.06, 0.32), Vector3(-0.4, -1.0, -0.2))
	_arm("r", Vector3(0.22, -0.06, 0.32), Vector3(0.4, -1.0, -0.2))
	# salto até o topo; a altura vem do impulso, e do comprimento dos braços
	var up := t0 + 9.0 + 5.0 * clampf(hang - 0.86 * z, 0.0, 0.4)
	_key(up, Vector3(0, hang, face - 0.36), Vector3(0, 1, 0.04), Vector3(-0.13, hang - 0.72, face - 0.40), Vector3(0.15, clampf(hang - 0.38, 0.45, 0.85), face - 0.15), -0.7, 0.95, Vector3(-0.5, 0.2, 1), Vector3(0.25, 0.3, 1.0).lerp(Vector3(1.0, 0.3, 0.2), big))
	_both(hl, hr, Vector3(0.22, -1.0, 0.5))
	_key(up + 9, Vector3(0, hang + 0.03, face - 0.33), Vector3(0, 1, 0.08), Vector3(-0.14, hang - 0.55, face - 0.20), Vector3(0.15, clampf(hang - 0.38, 0.45, 0.85), face - 0.15), 0.5, 0.95, Vector3(-1.0, 0.3, 0.3), Vector3(1.0, 0.3, 0.3))
	_both(hl, hr, Vector3(0.25, -1.0, 0.4))
	# puxa: o peito chega à altura do topo, cotovelos para baixo e para trás
	_key(up + 24, Vector3(0.0, h - 0.32 + chest, face - 0.31), Vector3(0, 0.95, 0.28), Vector3(-0.17, h - 0.95 + chest, face - 0.15), Vector3(0.17, h - 1.10 + chest, face - 0.15), 0.9, 0.8, Vector3(-1.0, 0.3, 0.3), Vector3(1.0, 0.3, 0.3))
	_both(hl, hr, Vector3(0.45, -0.45, -1.0))
	# vira o peito por cima das mãos, cotovelos atrás
	_key(up + 33, Vector3(0.0, h - 0.04 + chest, face - 0.24), Vector3(0, 0.80, 0.60), Vector3(-0.15, h - 0.80 + chest, face - 0.18), Vector3(0.17, h - 0.86 + chest, face - 0.18), 0.4, 0.3, Vector3(-1.0, 0.3, 0.4), Vector3(1.0, 0.3, 0.4))
	_both(hl, hr, Vector3(0.40, 0.15, -1.0))
	# empurra até esticar os braços, mãos ao lado do quadril
	_key(up + 43, Vector3(0.0, h + 0.16 + push, face - 0.17), Vector3(0, 0.86, 0.50), Vector3(-0.13, h - 0.66 + push, face - 0.26), Vector3(0.20, h - 0.60 + push, face - 0.28), -0.4, -0.4)
	_both(hl, hr, Vector3(0.45, 0.0, -1.0))
	# a perna direita sobe por fora com o peso nas duas mãos
	_key(up + 51, Vector3(0.03, h + 0.21 + push, face - 0.08), Vector3(-0.20, 0.80, 0.55), Vector3(-0.12, h - 0.58 + push, face - 0.26 - 0.05 * big), Vector3(0.54, h + 0.14, face - 0.20), -0.2, 0.0, Vector3(-0.25, 0.3, 1.0), Vector3(1.0, 0.7, 0.3))
	_both(hl, hr, Vector3(0.6, 0.0, -1.0))
	# a direita solta para a perna passar; a esquerda fica até o fim
	_key(up + 56, Vector3(0.04, h + 0.20 + push, face - 0.02), Vector3(-0.24, 0.84, 0.46), Vector3(-0.12, h - 0.50 + push, face - 0.28 - 0.06 * big), Vector3(0.50, h + 0.20, face + 0.02), -0.4, 0.1, Vector3(-0.3, 0.2, 1), Vector3(1.0, 0.8, 0.4))
	_hold("l", hl, Vector3(-0.8, 0.0, -0.9))
	_arm("r", Vector3(0.30, -0.44, 0.02), Vector3(0.9, 0.0, -0.9))
	_key(up + 61, Vector3(0.05, h + 0.21 + push, face + 0.10), Vector3(-0.32, 0.84, 0.42), Vector3(-0.12, h - 0.34 + push, face - 0.30), Vector3(0.44, h + 0.18, 0.12), -0.6, 0.1, Vector3(-0.5, 0.3, 1).lerp(Vector3(-1.2, 0.9, 0.1), big), Vector3(1.0, 0.8, 0.5))
	_hold("l", hl, Vector3(-0.8, 0.0, -0.8))
	_arm("r", Vector3(0.42, -0.34, 0.12), Vector3(1.0, -0.1, -0.8))
	if half > 0.25: # largo: senta no topo antes de passar a outra perna
		_key(up + 70, Vector3(0.05, h + 0.22 + push, -0.14), Vector3(-0.30, 0.88, 0.34), Vector3(-0.10, h + 0.20, face - 0.10), Vector3(0.38, h + 0.16, back + 0.02), -0.7, 0.05, Vector3(-0.7, 0.9, 0.6).lerp(Vector3(-1.2, 1.1, 0.2), big), Vector3(0.8, 0.8, 0.7))
		_hold("l", hl, Vector3(-0.8, 0.0, -0.9))
		_arm("r", Vector3(0.44, -0.20, 0.18), Vector3(1.0, -0.2, -0.7))
		up += 17.0
	_key(up + 70, Vector3(0.05, h + 0.18 + push, back - 0.04), Vector3(-0.30, 0.88, 0.34), Vector3(-0.06, h + 0.16, face - 0.34), Vector3(0.34, h - 0.16, back + 0.34), -0.8, 0.0, Vector3(-0.7, 0.4, 0.8).lerp(Vector3(-1.2, 1.1, 0.2), big), Vector3(0.7, 0.6, 1.0))
	if half > 0.25:
		_arm("l", Vector3(-0.38, -0.40, -0.06), Vector3(-0.8, 0.0, -0.9))
		up += 6.0 # a perna de trás tem mais topo para atravessar
	else:
		_hold("l", hl, Vector3(-0.8, 0.0, -0.9))
	_arm("r", Vector3(0.44, -0.16, 0.20), Vector3(1.0, -0.3, -0.6))
	# sentado na borda: a esquerda já empurrou para longe do muro, e ele cai com a gravidade do jogo
	var fall_t := up + 81
	_key(fall_t, Vector3(0.0, h - 0.08 + push, back + 0.23), Vector3(-0.08, 0.98, 0.14), Vector3(-0.10, h + 0.19, back + 0.12), Vector3(0.16, h - 0.76 + push, back + 0.40), -0.3, -0.2, Vector3(-0.5, 0.9, 1.0), Vector3(0.25, 0.3, 1.0))
	_arm("l", Vector3(-0.40, -0.42, -0.10), Vector3(-0.6, -0.3, -1.0))
	_arm("r", Vector3(0.44, -0.12, 0.20), Vector3(0.9, -0.5, -0.5))
	var drop := maxf(0.05, h - 0.08 + push - 0.78 * z - g)
	var air := maxf(8.0, sqrt(2.0 * drop / 18.0) * 60.0)
	var mid := h - 0.08 + push - drop * 0.30
	_key(fall_t + air * 0.55, Vector3(0, mid, back + 0.40), Vector3(0, 1, 0.10), Vector3(-0.13, maxf(mid - 0.62 * z, 0.20 + g), back + 0.48), Vector3(0.14, maxf(mid - 0.74 * z, 0.15 + g), back + 0.46), -0.4, -0.35)
	_arm("l", Vector3(-0.47, -0.36, 0.02), Vector3(-0.6, -0.5, -1.0))
	_arm("r", Vector3(0.44, -0.18, 0.16), Vector3(0.7, -0.6, -0.8))
	var land := fall_t + air
	_key(land, Vector3(0, 0.78 * z + g, back + 0.52), Vector3(0, 1, 0.16), Vector3(-0.14, sole + g, back + 0.60), Vector3(0.14, sole + g, back + 0.52), 0.0, 0.0)
	_arm("l", Vector3(-0.38, -0.27, 0.18), Vector3(-0.7, -0.6, -0.8))
	_arm("r", Vector3(0.39, -0.21, 0.22), Vector3(0.7, -0.7, -0.7))
	var soft := clampf(0.10 + drop * 0.17, 0.10, 0.30)
	_key(land + 9, Vector3(0, 0.80 * z - soft + g, back + 0.60), Vector3(0, 1, 0.36), Vector3(-0.14, sole + g, back + 0.60), Vector3(0.14, sole + g, back + 0.52), 0.0, 0.0)
	_arm("l", Vector3(-0.30, -0.32, 0.26), Vector3(-0.8, -0.7, -0.6))
	_arm("r", Vector3(0.31, -0.29, 0.28), Vector3(0.8, -0.7, -0.6))
	_key(land + 23, Vector3(0, 0.88 * z + g, back + 0.78), Vector3(0, 1, 0.14), Vector3(-0.12, sole + g, back + 0.60), Vector3(0.12, 0.22 + g, back + 0.62), 0.0, -0.6)
	_arm("l", Vector3(-0.16, -0.26, 0.32), Vector3(-0.6, -1.0, -0.3))
	_arm("r", Vector3(0.18, -0.26, 0.26), Vector3(0.6, -1.0, -0.4))
	leave = 1.4

## As duas mãos no topo, com os cotovelos espelhados.
func _both(l: Vector3, r: Vector3, elbow: Vector3):
	_hold("l", l, Vector3(-elbow.x, elbow.y, elbow.z))
	_hold("r", r, elbow)

## Interpolação cúbica monótona: contato repetido em dois quadros não se mexe entre eles.
static func _slope(d0: float, d1: float, h0: float, h1: float) -> float:
	if d0 * d1 <= 0.0: return 0.0
	var w1 := 2.0 * h1 + h0
	var w2 := h1 + 2.0 * h0
	return (w1 + w2) / (w1 / d0 + w2 / d1)

func _at(name: String, t: float):
	var i := 0
	var last := _keys.size() - 2
	while i < last and t > _keys[i + 1].t: i += 1
	var a: Dictionary = _keys[i]
	var b: Dictionary = _keys[i + 1]
	var h: float = b.t - a.t
	var u := clampf((t - a.t) / h, 0.0, 1.0)
	var vector: bool = a[name] is Vector3
	var p0: Vector3 = a[name] if vector else Vector3(a[name], 0, 0)
	var p1: Vector3 = b[name] if vector else Vector3(b[name], 0, 0)
	var d := (p1 - p0) / h
	var m0 := d
	var m1 := d
	if i > 0:
		var hp: float = a.t - _keys[i - 1].t
		var v = _keys[i - 1][name]
		var e: Vector3 = (p0 - (v if vector else Vector3(v, 0, 0))) / hp
		for c in (3 if vector else 1): m0[c] = _slope(e[c], d[c], hp, h)
	elif _launch.has(name): # herda a velocidade que essa parte já tinha
		m0 = _launch[name]
	if i < last:
		var hn: float = _keys[i + 2].t - b.t
		var v = _keys[i + 2][name]
		var e: Vector3 = ((v if vector else Vector3(v, 0, 0)) - p1) / hn
		for c in (3 if vector else 1): m1[c] = _slope(d[c], e[c], h, hn)
	var u2 := u * u
	var u3 := u2 * u
	var out := p0 * (2 * u3 - 3 * u2 + 1) + m0 * h * (u3 - 2 * u2 + u) + p1 * (3 * u2 - 2 * u3) + m1 * h * (u3 - u2)
	return out if vector else out.x

static func _flip(v: Vector3) -> Vector3: ## s para a frente vira -Z
	return Vector3(v.x, v.y, -v.z)

## Raiz no passo k: debaixo do quadril; sobe com ele quando passa da altura de quem está em pé.
func root(k: int) -> Transform3D:
	var hip: Vector3 = _at("hip", k)
	var at := frame * Vector3(hip.x, 0, -hip.z)
	at.y = maxf(Vehicle.height(at), frame.origin.y + hip.y - 0.90 * z)
	return Transform3D(frame.basis, at)

## Monta o corpo inteiro em cada passo, com as medidas de `rig`.
func bake(rig: Rig):
	# Parte exatamente de onde o corpo está: pés, quadril e mãos.
	var here := frame.affine_inverse() * rig.global_transform * moved
	var first: Dictionary = _keys[0]
	var j := rig._joints
	first.hip = _flip(here * ((j[2] + j[3]) * 0.5))
	first.up = _flip(here.basis * ((j[0] + j[1]) * 0.5 - (j[2] + j[3]) * 0.5)).normalized()
	first.fl = _flip(here * j[11])
	first.fr = _flip(here * j[12])
	# O pé do impulso pode ter ficado lá atrás: ele dá o passo pelo ar. Longe demais para o tempo
	# do primeiro quadro-chave, chega ao lugar só na hora de empurrar.
	var step_l: float = _keys[1].fl.z - first.fl.z
	if step_l > 0.75:
		_keys[1].fl = Vector3(_keys[1].fl.x, _keys[1].fl.y + 0.17, first.fl.z + (_keys[2].fl.z - first.fl.z) * 0.55)
		_keys[1].tl = -0.35
	var hop := 0.0 if step_l > 0.75 else minf(0.10, maxf(0.0, step_l - 0.12) * 0.25)
	first.hl = _flip(here * j[7])
	first.hr = _flip(here * j[8])
	for i in 2: first["el" if i == 0 else "er"] = _flip(here.basis * (j[5 + i] - (j[i] + j[7 + i]) * 0.5)).normalized()
	first.gun = _flip(here.basis * -rig.gun.basis.z)
	if rig._trail.size() == 2 and rig._trail[0].size() == 13:
		var to := frame.affine_inverse().basis
		var v := func(k: int) -> Vector3: return _flip(to * (rig._trail[1][k] - rig._trail[0][k])).limit_length(0.30)
		_launch = {"hip": (v.call(2) + v.call(3)) * 0.5, "fl": v.call(11), "fr": v.call(12), "hl": v.call(7), "hr": v.call(8)}
	for k in ticks + 1:
		var q := PackedVector3Array()
		q.resize(13)
		var hip := _flip(_at("hip", k))
		var up := _flip(_at("up", k)).normalized()
		var across := (Vector3.RIGHT - up * up.x).normalized()
		var wide := (rig.hips[1] - rig.hips[0]).length() * 0.5
		q[HIP_L] = hip - Vector3.RIGHT * wide
		q[HIP_R] = hip + Vector3.RIGHT * wide
		var tall := ((rig.shoulders[0] + rig.shoulders[1]) * 0.5 - (rig.hips[0] + rig.hips[1]) * 0.5).length()
		var chest := hip + up * tall
		wide = (rig.shoulders[1] - rig.shoulders[0]).length() * 0.5
		# A mão está presa: se o braço não chega, é o tronco que se inclina para ela.
		var span: float = (rig.len_arm[0] + rig.len_arm[1]) * 0.985
		var grabs := [_at("gl", k), _at("gr", k)]
		var hands := [_flip(_at("hl", k)), _flip(_at("hr", k))]
		var upright := chest
		for n in 8:
			var pull := Vector3.ZERO
			for i in 2:
				var g: float = grabs[i]
				if g <= 0.0: continue
				var to: Vector3 = hands[i] + Vector3(0, 0.02, 0.075) * g - (chest + across * wide * (-1.0 if i == 0 else 1.0))
				pull += to.normalized() * maxf(0.0, to.length() - span) * smoothstep(0.0, 1.0, g)
			if pull.length() < 0.001: break
			chest = hip + (chest + pull - hip).normalized() * tall
			up = (chest - hip).normalized()
			across = (Vector3.RIGHT - up * up.x).normalized()
		if half > THIN + 0.01 or top < 0.7: # o braço livre vai junto com o tronco que se debruça
			for i in 2: hands[i] += (chest - upright) * (1.0 - smoothstep(0.0, 1.0, grabs[i]))
		q[SH_L] = chest - across * wide
		q[SH_R] = chest + across * wide
		var nod := (up + Vector3(0, 0.55, -0.10)).normalized()
		q[HEAD] = chest + nod * (rig._crown() - (rig.shoulders[0] + rig.shoulders[1]) * 0.5).length()
		var soles := []
		for i in 2:
			var side: String = ["l", "r"][i]
			var goal := _flip(_at("f" + side, k))
			if i == 0 and k < _keys[1].t: goal.y += hop * sin(PI * k / float(_keys[1].t))
			q[KN_L + i] = Rig._joint(q[HIP_L + i], goal, rig.len_leg[0], rig.len_leg[1], _flip(_at("k" + side, k)))
			q[AN_L + i] = q[KN_L + i] + (goal - q[KN_L + i]).limit_length(rig.len_leg[1])
			soles.append(Basis(Vector3.UP, 0.10 if i == 0 else -0.10) * Basis(Vector3.RIGHT, _at("t" + side, k)))
			var grab: float = grabs[i]
			# o pulso fica acima da palma espalmada
			var hand: Vector3 = hands[i] + Vector3(0, 0.02, 0.075) * grab
			q[HA_L + i] = hand
		_bodies.append(q)
		_soles.append(soles)
		_grip.append(grabs)

	# joelhos amaciados: a troca de lado da dobra não pode ser de um passo para o outro
	var sharp := _bodies.duplicate(true)
	for k in ticks + 1:
		for j2: int in [HEAD, KN_L, KN_R]:
			var sum := Vector3.ZERO
			var total := 0.0
			for d in range(-7, 8):
				var w := exp(-d * d / 16.0)
				total += w
				sum += sharp[clampi(k + d, 0, ticks)][j2] * w
			_bodies[k][j2] = sum / total
	# o que ainda separa o primeiro passo da pose real se desfaz em um sexto de segundo
	var off := PackedVector3Array()
	for j2 in 13: off.append(here * j[j2] - _bodies[0][j2] if j2 not in [EL_L, EL_R] else Vector3.ZERO)
	for k in mini(11, ticks):
		for j2 in 13: _bodies[k][j2] += off[j2] * (1.0 - smoothstep(0.0, 11.0, float(k)))
	# braços por último, com os ombros no lugar: osso nenhum estica
	var aim := {"l": PackedVector3Array(), "r": PackedVector3Array()}
	for side: String in aim:
		for k in ticks + 1: aim[side].append(_flip(_at("e" + side, k)))
	for k in ticks + 1:
		var q := _bodies[k]
		var lift := []
		var flat := []
		for i in 2:
			var side: String = "l" if i == 0 else "r"
			var to := q[HA_L + i] - q[SH_L + i]
			var dir := to.normalized()
			var far: float = to.length() / (rig.len_arm[0] + rig.len_arm[1])
			# esticado para cima ou para a frente, o ombro acompanha; com o peso na mão, sobe
			var rise := dir * 0.050 * smoothstep(0.80, 1.02, far) * clampf(1.0 + dir.y, 0.0, 1.0)
			rise += Vector3.UP * 0.028 * float(_grip[k][i]) * maxf(0.0, -dir.y)
			lift.append(rise)
			var pole := Vector3.ZERO
			for d in range(-6, 7): pole += aim[side][clampi(k + d, 0, ticks)] * exp(-d * d / 14.0)
			var from := q[SH_L + i] + rise
			q[EL_L + i] = Rig._joint(from, q[HA_L + i], rig.len_arm[0], rig.len_arm[1], pole.normalized())
			# Passou do que o pulso dobra: o calcanhar da mão levanta e o apoio fica na base dos dedos.
			var ahead := Vector3(-0.22 if i == 0 else 0.22, -0.06, -1.0).normalized()
			var knuckle := q[HA_L + i] + ahead * KNUCKLE
			var lean := 0.0
			if float(_grip[k][i]) > 0.0:
				for n in 3:
					var along := (q[HA_L + i] - q[EL_L + i]).normalized()
					lean = maxf(0.0, ahead.angle_to(along) - WRIST) * smoothstep(0.0, 1.0, _grip[k][i])
					q[HA_L + i] = knuckle - ahead.rotated(ahead.cross(along).normalized(), lean) * KNUCKLE
					q[EL_L + i] = Rig._joint(from, q[HA_L + i], rig.len_arm[0], rig.len_arm[1], pole.normalized())
			flat.append([(knuckle - q[HA_L + i]).normalized(), lean])
			q[HA_L + i] = q[EL_L + i] + (q[HA_L + i] - q[EL_L + i]).limit_length(rig.len_arm[1])
		_bodies[k] = q
		_lift.append(lift)
		_palm.append(flat)

## Pontos do passo atual no espaço da raiz.
func points() -> PackedVector3Array:
	var k := clampi(tick, 0, ticks)
	var into := placed.affine_inverse() * frame
	var q := PackedVector3Array()
	for p in _bodies[k]: q.append(into * p)
	return q

## Fuzil nas costas: perto do topo do muro ele deita de través, para o cano não entrar na parede.
func _clear_top(rig: Rig, hung: Transform3D) -> Transform3D:
	var into := frame.affine_inverse() * placed
	var level := Carry._aim(Vector3(-1.0, 0.12, 0.05), Vector3(-0.2, 0.25, 1.0))
	# de través em relação ao chão, e não ao corpo, que está inclinado; e um palmo mais alto
	var flat := Transform3D(level, hung.origin + rig.torso.transform.basis.y * 0.12)
	var need := 0.0
	while need < 1.0:
		var g := hung.interpolate_with(flat, need)
		var hit := false
		for p: Vector3 in rig._gun_points():
			var at := into * (g * p)
			hit = hit or absf(at.z) < half + 0.22 and at.y < top + 0.07
		if not hit: break
		need += 0.05
	_flat = move_toward(lerpf(_flat, need, 0.30), need, 0.01)
	return hung.interpolate_with(flat, _flat)

func pose(rig: Rig):
	var k := clampi(tick, 0, ticks)
	var q := points()
	rig._pose_points(q, _soles[k], true)
	if climbing:
		rig.gun.transform = _clear_top(rig, rig._slung())
	else: # fuzil na mão direita, cano para o alto e para a frente
		var turn := Rig._aligned(-(placed.basis.inverse() * frame.basis * _flip(_at("gun", k))).normalized(), Vector3.UP)
		rig.gun.transform = Transform3D(turn, q[HA_R] - turn * rig._wrist_in_gun(rig.reach > 0.4))
	# Os treze pontos não dizem para onde virar o antebraço nem a mão: isso é daqui.
	var into := placed.basis.inverse() * frame.basis
	var joint: Array[Vector3] = [q[SH_L] + into * _lift[k][0], q[SH_R] + into * _lift[k][1]]
	rig._pose_girdle(rig.torso.transform, joint)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var grab := smoothstep(0.0, 1.0, _grip[k][i])
		var along := (q[HA_L + i] - q[EL_L + i]).normalized()
		# solta: dedos no rumo do antebraço, palma para dentro e um pouco para baixo
		var fingers := (along + Vector3(-s * 0.10, -0.12, 0.0)).normalized()
		var palm := Vector3(-s, -0.75, 0.25).normalized()
		if i == 1 and not climbing: # a do fuzil é a do punho da arma
			fingers = rig.gun.basis * Rig.grip_fingers(rig.reach > 0.4)
			palm = rig.gun.basis * Rig.GRIP_P.normalized()
		else:
			if grab > 0.0: # palma no topo, dedos para a frente e um pouco para fora
				fingers = fingers.slerp(into * (_palm[k][i][0] as Vector3), grab).normalized()
				palm = palm.slerp(Vector3.DOWN, grab).normalized()
			rig._open_hand("Left" if i == 0 else "Right", grab, _palm[k][i][1])
		palm = (palm - fingers * palm.dot(fingers)).normalized()
		rig._bend_arm(i, joint[i], q[EL_L + i], q[HA_L + i], fingers, palm, q[EL_L + i] - (joint[i] + q[HA_L + i]) * 0.5)

## Pose final no formato do banco, para a busca continuar dela.
func ending(rig: Rig) -> Dictionary:
	tick = ticks
	var q := points()
	var hip := (q[HIP_L] + q[HIP_R]) * 0.5
	var feet := []
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		feet.append({"side": s, "ankle": q[AN_L + i], "knee": q[KN_L + i] - Vector3(0, hip.y, 0), "yaw": 0.10 if i == 0 else -0.10, "tilt": _at("tl" if i == 0 else "tr", ticks), "down": q[AN_L + i].y < 0.171})
	return {"hip": Vector3(0, hip.y - rig.pivot - rig.hips[0].y, 0), "rot": Vector3(-0.15, 0, 0), "twist": 0.0, "phase": 0.0, "feet": feet, "v": Vector3.ZERO, "path": PackedVector3Array()}
