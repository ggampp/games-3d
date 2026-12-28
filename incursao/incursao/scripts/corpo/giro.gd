extends RefCounted
## Quem está parado e gira: os pés ficam presos no chão e dão passos quando o corpo se
## afasta deles. Ordem, elevação e avanço de cada passo vêm das tomadas CMU 69_17 e 69_18:
## o pé de dentro da curva pisa primeiro, o de fora vem depois e sobe mais.
const STILL := ["Repouso", "Ajoelhado"]
static var curves: Dictionary = {}
var active := false
var steps := 0
var foot := -1 ## pé no ar
var u := 0.0
var rate := 0.0 ## giro do corpo, em rad/s
var at := [Vector3.ZERO, Vector3.ZERO] ## centro da sola, no mundo
var turn := [0.0, 0.0]
var secs := 0.34
var rise := 0.0
var _from := Vector3.ZERO
var _from_turn := 0.0
var _inner := false
var _calm := 0
var _yaw := 0.0
var _shift := 0.0
var _twist := 0.0
var _push := Vector3.ZERO ## no mundo
var _push_t := 0
var _sway := Vector3.ZERO

func _init():
	if curves.is_empty():
		curves = JSON.parse_string(FileAccess.get_file_as_string("res://dados/cmu.json")).giro

static func curve(row: Array, k: float) -> float:
	var x := clampf(k, 0.0, 1.0) * (row.size() - 1)
	var i := mini(int(x), row.size() - 2)
	return lerpf(row[i], row[i + 1], x - i)

## `pose` chega com os pés já corrigidos; `home` são os do banco, para onde eles querem voltar.
func apply(pose: Dictionary, home: Array, clip: Dictionary, motion, blending: bool, support) -> bool:
	rate = lerpf(rate, wrapf(motion.yaw - _yaw, -PI, PI) * 60.0, 0.35)
	_yaw = motion.yaw
	if clip.name not in STILL or blending or motion.velocity.length() > 0.12:
		active = false
		_push_t = 0
		_sway = Vector3.ZERO
		foot = -1
		_shift = 0.0
		_twist = lerpf(_twist, 0.0, 0.2)
		return false
	var root := Transform3D(Basis(Vector3.UP, motion.yaw), motion.position)
	_push_t = maxi(0, _push_t - 1)
	var shoved := root.basis.inverse() * _push if _push_t > 0 else Vector3.ZERO
	_sway = _sway.lerp(shoved * 0.45, 0.22)
	if shoved != Vector3.ZERO:
		home = home.duplicate(true)
		for f: Dictionary in home: f.ankle += shoved
	var kneeling: bool = clip.name == "Ajoelhado"
	if not active:
		active = true
		_calm = 0
		for i in 2:
			at[i] = root * support.sole(pose.feet[i])
			turn[i] = motion.yaw + pose.feet[i].yaw
	_calm = _calm + 1 if absf(rate) < 0.15 else 0
	var need := [0.0, 0.0]
	for i in 2:
		var spot: Vector3 = root * support.sole(home[i])
		var off := absf(wrapf(motion.yaw + home[i].yaw - turn[i], -PI, PI))
		var far := Vector2(at[i].x - spot.x, at[i].z - spot.z).length()
		# parado há um terço de segundo, desfaz a base torta que sobrou
		need[i] = maxf(off / (0.20 if _calm > 20 else 0.50), far / (0.06 if _calm > 20 else (0.085 if _push_t > 0 else 0.17)))
	if kneeling: # o joelho direito é o eixo: o pé de trás varre junto com o corpo
		need[1] = 0.0
		at[1] = root * support.sole(pose.feet[1])
		turn[1] = motion.yaw + pose.feet[1].yaw
	if foot < 0 and need.max() > 1.0:
		var lag := wrapf(motion.yaw + (home[0].yaw + home[1].yaw - turn[0] - turn[1]) * 0.5, -PI, PI)
		var inside := 0 if lag > 0.0 else 1
		foot = inside if need[inside] > 0.45 * need[1 - inside] else 1 - inside
		_inner = foot == inside
		u = 0.0
		secs = clampf(0.36 - 0.045 * absf(rate), 0.17, 0.36)
		_from = at[foot]
		_from_turn = turn[foot]
		steps += 1
	rise = 0.0
	if foot >= 0:
		u = minf(1.0, u + 1.0 / 60.0 / secs)
		var data: Dictionary = curves["dentro" if _inner else "fora"]
		var k := curve(data.turn, u)
		# pisa adiantado, onde o corpo vai estar
		var lead := clampf(rate * ((1.0 - u) * secs + 0.10), -0.60, 0.60)
		var goal: Transform3D = Transform3D(Basis(Vector3.UP, motion.yaw + lead), motion.position)
		var spot: Vector3 = goal * support.sole(home[foot])
		at[foot] = _from.lerp(Vector3(spot.x, _from.y, spot.z), k)
		turn[foot] = _from_turn + wrapf(motion.yaw + lead + home[foot].yaw - _from_turn, -PI, PI) * k
		# o pé contorna o outro por fora em vez de cortar por cima dele
		var out: Vector3 = at[foot] - at[1 - foot]
		out.y = 0.0
		if out.length() < 0.19:
			at[foot] += (out.normalized() if out.length() > 0.02 else root.basis.x * home[foot].side) * (0.19 - out.length()) * sin(u * PI)
		rise = curve(data.lift, u) * 1.5 + 0.012 * sin(u * PI)
	for i in 2:
		var f: Dictionary = pose.feet[i]
		# o tornozelo não torce mais do que isto: daí em diante o pé gira sobre a planta
		var twist := clampf(wrapf(turn[i] - motion.yaw, -PI, PI), -1.05, 1.05)
		turn[i] = motion.yaw + twist
		if kneeling and i == 1:
			continue
		var tall: float = f.ankle.y
		f.yaw = twist
		var spot: Vector3 = root.affine_inverse() * at[i]
		var ankle: Vector3 = f.ankle + spot - support.sole(f)
		f.ankle = Vector3(ankle.x, tall + (rise if i == foot else 0.0), ankle.z)
		if f.has("knee"):
			f.knee = f.knee.rotated(Vector3.UP, clampf(twist - home[i].yaw, -0.9, 0.9) * 0.7)
		f.support = 1.0 if i != foot else 1.0 - sin(u * PI)
	# o peso passa para o pé que fica, e a pelve olha para o meio dos dois
	var weight := 0.0 if foot < 0 else (0.024 if foot == 0 else -0.024) * sin(u * PI)
	_shift = lerpf(_shift, weight, 0.25)
	var between: float = (wrapf(turn[0] - motion.yaw - home[0].yaw, -PI, PI) + wrapf(turn[1] - motion.yaw - home[1].yaw, -PI, PI)) * 0.5
	_twist = lerpf(_twist, clampf(between, -0.9, 0.9) * (0.25 if kneeling else 0.5), 0.3)
	pose.hip.x += _shift + _sway.x
	pose.hip.z += _sway.z
	if foot >= 0 and u >= 1.0: # pisou; o outro pode sair no próximo quadro
		foot = -1
		_calm = 0
	return true

## Um golpe desequilibra: os pés dão um passo no rumo do empurrão e voltam à base.
func shove(dir: Vector3, power: float):
	_push = Vector3(dir.x,0,dir.z).normalized()*clampf(power,0.0,1.6)*0.15
	_push_t = 26

## Fica preso onde os pés já estão, sem salto: quem acabou de se levantar.
func plant(soles: Array, turns: Array, yaw: float):
	active = true
	foot = -1
	at = soles.duplicate()
	turn = turns.duplicate()
	_yaw = yaw
	rate = 0.0
	_calm = 0

func twist() -> float:
	return _twist
