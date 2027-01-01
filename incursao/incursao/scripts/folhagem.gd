class_name Folhagem
extends RefCounted
## As plantas da Amazônia feitas em código com as folhas de art/mata/viva.png: uma textura só, um material só.
## O sub-bosque, a beira do rio, o que sobe pelos troncos e as copas das árvores da terra saem daqui.
## As folhas vêm de models/fontes/mata/viva.py; o que cada planta imita está em GUIA-MATA.md.
## Nos vértices: UV.y = quanto a parte balança; UV2 = lugar na folha de texturas; COLOR.a = 0 onde não há foto.

const FOLHA := "res://art/mata/viva.png"
const LADO := 2048.0
## O mesmo que CELULAS em viva.py: x, y, largura e altura.
const ONDE := {
	"ramo_c": Rect2(0, 0, 512, 512), "ramo_d": Rect2(512, 0, 512, 512), "leque": Rect2(1024, 0, 512, 512), "trepadeira": Rect2(1536, 0, 512, 512),
	"muda": Rect2(0, 512, 512, 512), "epifita": Rect2(512, 512, 512, 512), "galhada": Rect2(1024, 512, 512, 512), "folhas_chao": Rect2(1536, 512, 512, 512),
	"cortina": Rect2(0, 1024, 768, 1024), "folha_larga": Rect2(768, 1024, 128, 512), "ramo_a": Rect2(768, 1536, 256, 512), "raizes": Rect2(1024, 1024, 1024, 512),
	"palha": Rect2(1024, 1536, 256, 512), "flor_heliconia": Rect2(1280, 1536, 256, 512), "palma": Rect2(1536, 1536, 256, 512), "samambaia": Rect2(1792, 1536, 256, 512),
}
const PAU := Color(0.100, 0.085, 0.062, 0.0) ## haste e galho, sem foto
const PAU_CLARO := Color(0.215, 0.195, 0.155, 0.0) ## galho de árvore de casca clara
const VERDE := Color(0.085, 0.115, 0.040, 0.0)

var st := SurfaceTool.new()
var dado := RandomNumberGenerator.new()


func _init(semente: int) -> void:
	dado.seed = semente
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


## Uma planta pronta: Folhagem.faz(7, "arbusto", [8]).
static func faz(semente: int, qual: String, args := []) -> ArrayMesh:
	var f := Folhagem.new(semente)
	f.callv(qual, args)
	return f.st.commit()


static func material(tom: Color, balanco: float, rasteiro := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Terrain.shade("foliage")
	m.set_shader_parameter("skin", load(FOLHA))
	m.set_shader_parameter("tone", Vector3(tom.r, tom.g, tom.b))
	m.set_shader_parameter("tint", Color(0.13, 0.25, 0.07))
	m.set_shader_parameter("sway", balanco)
	m.set_shader_parameter("glow", Vector3(0.44, 0.56, 0.22)) # folha grossa de sombra: deixa passar menos luz
	m.set_shader_parameter("pisa", 1.0 if rasteiro else 0.0)
	return m


# --- peças ----------------------------------------------------------------------

func _v(p: Vector3, celula: Rect2, u: float, v: float, mexe: float) -> void:
	st.set_uv(Vector2(0.5, mexe))
	st.set_uv2((celula.position + Vector2(u, v) * celula.size) / LADO)
	st.add_vertex(p)


func _tom(de := 0.8, ate := 1.15) -> void:
	var s := dado.randf_range(de, ate)
	st.set_color(Color(s, s, s))


## Cartão com a foto de um galho: sai de `pe` na direção `rumo`, com `lado` de meia largura, e verga na ponta.
## A luz vem de `n`, o lado da copa em que ele está, e não da face plana.
func cartao(qual: String, pe: Vector3, rumo: Vector3, lado: Vector3, n: Vector3, cai: float, mexe := Vector2(0.4, 0.8)) -> void:
	var c: Rect2 = ONDE[qual]
	var linhas := [[pe, 1.0, mexe.x], [pe + rumo * 0.55, 0.45, (mexe.x + mexe.y) * 0.5], [pe + rumo + Vector3.DOWN * cai, 0.0, mexe.y]]
	st.set_normal(n)
	for i in 2:
		for v: Array in [[i, -1.0], [i + 1, -1.0], [i, 1.0], [i, 1.0], [i + 1, -1.0], [i + 1, 1.0]]:
			var l: Array = linhas[v[0]]
			_v(l[0] + lado * v[1], c, 0.5 + 0.5 * v[1], l[1], l[2])


## Cartão reto, de quatro cantos: o pé (ou o alto, no que pende) no centro de `de`.
func placa(qual: String, de: Vector3, ate: Vector3, lado: Vector3, n: Vector3, mexe: Vector2, pende := false) -> void:
	var c: Rect2 = ONDE[qual]
	var a := 0.0 if pende else 1.0
	st.set_normal(n)
	for v: Array in [[de, -1.0, a, mexe.x], [ate, -1.0, 1.0 - a, mexe.y], [de, 1.0, a, mexe.x], [de, 1.0, a, mexe.x], [ate, -1.0, 1.0 - a, mexe.y], [ate, 1.0, 1.0 - a, mexe.y]]:
		_v(v[0] + lado * v[1], c, 0.5 + 0.5 * v[1], v[2], v[3])


## Folha comprida e arqueada, dobrada na nervura.
func lamina(qual: String, pe: Vector3, rumo: float, comprida: float, larga: float, sobe: float, cai: float, partes: int, claro := 1.0) -> void:
	var c: Rect2 = ONDE[qual]
	var fora := Vector3(cos(rumo), 0, sin(rumo))
	var lado := Vector3(-fora.z, 0, fora.x) * larga * 0.5
	var dobra := Vector3.DOWN * larga * 0.14
	st.set_normal((Vector3.UP + fora * 0.45).normalized())
	for i in partes:
		var ponto := []
		for t: float in [float(i) / partes, float(i + 1) / partes]:
			ponto.append([pe + fora * comprida * t * (1.0 - 0.15 * t) + Vector3.UP * (sobe * t - cai * t * t), t])
		var s := claro * lerpf(0.5, 1.0, (i + 0.5) / partes) # o miolo da touceira fica na sombra
		st.set_color(Color(s, s, s))
		for meia: float in [-1.0, 1.0]:
			for v: Array in [[0, 0.0], [1, 0.0], [0, meia], [0, meia], [1, 0.0], [1, meia]]:
				var r: Array = ponto[v[0]]
				_v(r[0] + lado * v[1] + (dobra if v[1] != 0.0 else Vector3.ZERO), c, 0.5 + 0.5 * v[1], 1.0 - r[1], r[1])


## Haste, galho ou raiz: vara de `faces` lados entre dois pontos.
func vara(de: Vector3, ate: Vector3, grossa: float, fina: float, cor: Color, mexe := 0.0, faces := 3) -> void:
	var d := (ate - de).normalized()
	var x := d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
	var y := x.cross(d)
	st.set_color(cor)
	st.set_uv(Vector2(0.5, mexe))
	st.set_uv2(Vector2.ZERO)
	for m in faces:
		var a := x * cos(TAU * m / faces) + y * sin(TAU * m / faces)
		var b := x * cos(TAU * (m + 1) / faces) + y * sin(TAU * (m + 1) / faces)
		st.set_normal((a + b).normalized())
		for v: Vector3 in [de + a * grossa, ate + a * fina, de + b * grossa, de + b * grossa, ate + a * fina, ate + b * fina]:
			st.add_vertex(v)


func _lado(d: Vector3, gira: float) -> Vector3:
	return d.cross(Vector3.UP).normalized().rotated(d, dado.randf_range(-gira, gira))


func _rumo(i: int, n: int, folga := 0.35) -> float:
	return TAU * i / n + dado.randf_range(-folga, folga)


# --- sub-bosque -----------------------------------------------------------------

## Arbusto de sombra, de hastes finas e folhas grandes: o que fecha a mata da canela ao peito.
func arbusto(n: int, folhas := ["ramo_c", "ramo_c", "ramo_a", "ramo_d"], hastes := true) -> void:
	for i in n:
		var a := _rumo(i, n)
		var d := Vector3(cos(a), dado.randf_range(0.8, 2.1), sin(a)).normalized()
		var qual: String = folhas[i % folhas.size()]
		var pe := Vector3(d.x, 0, d.z) * 0.05
		var solta := d * dado.randf_range(0.05, 0.42) # a folhagem começa um pouco acima do chão
		if hastes: # de longe ninguém vê
			vara(pe, pe + solta * 1.1, 0.010, 0.007, PAU, 0.1)
		var l := dado.randf_range(0.80, 1.20)
		_tom(0.78, 1.15)
		cartao(qual, pe + solta, d * l, _lado(d, 0.7) * l * (0.62 if qual == "ramo_c" else 0.50), (d + Vector3.UP * 0.7).normalized(), 0.22, Vector2(0.1, 0.9))


## Arvorezinha de três a cinco metros: haste fina e galhos folhudos da metade para cima.
func arvoreta(n: int, folhas := ["ramo_c", "ramo_d", "ramo_c"]) -> void:
	var torta := Vector3(dado.randf_range(-0.45, 0.45), 0, dado.randf_range(-0.45, 0.45))
	var em := func(t: float) -> Vector3: return torta * t * t + Vector3.UP * 4.0 * t
	for k in 3:
		vara(em.call(k / 3.0), em.call((k + 1) / 3.0), 0.024 - k * 0.006, 0.018 - k * 0.006, PAU, 0.08 + 0.2 * k)
	for i in n:
		var t := lerpf(0.34, 1.0, i / float(n - 1))
		var a := i * 2.4 + dado.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), dado.randf_range(-0.10, 0.7) + 1.4 * maxf(0.0, t - 0.8), sin(a)).normalized()
		var l := dado.randf_range(0.8, 1.35)
		_tom()
		cartao(folhas[i % folhas.size()], em.call(t), d * l, _lado(d, 0.9) * l * 0.55, (d + Vector3.UP).normalized(), 0.40, Vector2(0.3 * t, 0.3 + 0.6 * t))


## Roda de mudinhas da altura da canela, espalhadas em volta do centro.
func mudinhas(n: int, raio: float) -> void:
	for i in n:
		var a := i * 2.4 + dado.randf_range(-0.5, 0.5)
		var p := Vector3(cos(a), 0, sin(a)) * raio * sqrt((i + 0.5) / n)
		var h := dado.randf_range(0.20, 0.46)
		var g := dado.randf() * PI
		var inclina := Vector3(dado.randf_range(-0.3, 0.3), 0, dado.randf_range(-0.3, 0.3)) * h
		_tom(0.85, 1.25)
		for k in 2: # dois cartões cruzados, tombados para fora: de cima também se vê folha
			var l := Vector3(cos(g + k * PI / 2), 0, sin(g + k * PI / 2))
			var t := Vector3(-l.z, 0, l.x) * h * 0.35
			placa("muda", p, p + Vector3.UP * h * 0.92 + inclina + t, l * h * 0.55, Vector3.UP, Vector2(0.0, 0.7))


## Bananeira-brava (Heliconia): lâminas em pé e, em algumas, o cacho vermelho.
func heliconia(n: int, flores: int, partes := 4) -> void:
	for i in n:
		var a := _rumo(i, n, 0.3)
		var k := dado.randf_range(0.75, 1.15)
		lamina("folha_larga", Vector3(cos(a), 0, sin(a)) * 0.05, a, [0.55, 0.95, 1.25][i % 3] * k, 0.40, [2.7, 2.3, 1.6][i % 3] * k, [0.55, 0.9, 1.1][i % 3] * k, partes, dado.randf_range(0.60, 0.95))
	for i in flores:
		var a := dado.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * 0.16
		var h := dado.randf_range(0.9, 1.35)
		st.set_color(Color(1.15, 1.15, 1.15))
		for k in 2:
			var l := Vector3(cos(a + k * PI / 2), 0, sin(a + k * PI / 2))
			placa("flor_heliconia", p, p + Vector3.UP * h + Vector3(cos(a), 0, sin(a)) * 0.2, l * h * 0.38, (Vector3.UP + Vector3(l.z, 0, -l.x)).normalized(), Vector2(0.0, 0.5))


## Palmeira de leque nova (caranaí): hastes que saem do chão, cada uma com um leque deitado.
func leques(n: int) -> void:
	for i in n:
		var a := _rumo(i, n, 0.3)
		var fora := Vector3(cos(a), 0, sin(a))
		var h := dado.randf_range(0.9, 2.1)
		var ponta := fora * dado.randf_range(0.45, 1.0) + Vector3.UP * h
		vara(fora * 0.04, ponta, 0.014, 0.008, VERDE, 0.25)
		var l := dado.randf_range(0.75, 1.05)
		var d := (fora * 1.0 + Vector3.UP * dado.randf_range(-0.15, 0.7)).normalized()
		_tom(0.8, 1.15)
		cartao("leque", ponta - d * l * 0.42, d * l * 1.45, Vector3(-fora.z, 0, fora.x) * l * 0.72, (Vector3.UP + fora * 0.4).normalized(), 0.28, Vector2(0.3, 0.7))


## Palmeira nova, sem tronco: folhas de pena que saem do chão; as de baixo já secas.
func palmeirinha(n: int, partes := 4) -> void:
	for i in n:
		var k := dado.randf_range(0.75, 1.15)
		lamina("palma", Vector3.ZERO, _rumo(i, n, 0.25), 1.9 * k, 0.66, 2.3 * dado.randf_range(0.7, 1.3), 1.9 * k, partes, dado.randf_range(0.7, 1.15))
	for i in 2:
		lamina("palha", Vector3.ZERO, dado.randf() * TAU, 1.3, 0.55, 0.55, 0.75, maxi(1, partes - 2), 0.75)


func samambaia(n: int, partes := 3) -> void:
	for i in n:
		var k := dado.randf_range(0.75, 1.15)
		lamina("samambaia", Vector3.ZERO, _rumo(i, n, 0.25), 0.95 * k, 0.36, 0.80 * dado.randf_range(0.7, 1.3), 0.75 * k, partes, dado.randf_range(0.7, 1.2))


# --- no tronco e no alto --------------------------------------------------------

## Folhas que sobem agarradas ao tronco, de raio 1 e altura 1: a escala dá a medida.
func trepada(andares: int) -> void:
	for i in andares:
		var a := i * 2.1 + dado.randf_range(-0.4, 0.4)
		var y0 := float(i) / andares * 0.86
		var y1 := y0 + dado.randf_range(0.20, 0.30)
		var c: Rect2 = ONDE.trepadeira
		_tom(0.75, 1.2)
		for k in 3: # abraça uns 140 graus
			var b0 := a + (k - 1.5) * 0.82
			var b1 := b0 + 0.82
			var p0 := Vector3(cos(b0), 0, sin(b0))
			var p1 := Vector3(cos(b1), 0, sin(b1))
			st.set_normal(((p0 + p1).normalized() + Vector3.UP * 0.5).normalized())
			for v: Array in [[p0, y0, k, 1.0], [p0, y1, k, 0.0], [p1, y0, k + 1, 1.0], [p1, y0, k + 1, 1.0], [p0, y1, k, 0.0], [p1, y1, k + 1, 0.0]]:
				var gordo: float = 1.16 + 0.16 * sin(v[2] * 2.0 + i)
				_v(v[0] * gordo + Vector3.UP * v[1], c, v[2] / 3.0, v[3], 0.04)


## Bromélias e ninhos de samambaia agarrados à casca, para o lado +X; a origem fica na face do tronco.
func epifitas() -> void:
	for i in 3:
		var a := dado.randf_range(-0.9, 0.9)
		var d := Vector3(cos(a), 0.9, sin(a) * 1.2).normalized()
		var l := dado.randf_range(0.5, 0.85)
		_tom(0.8, 1.15)
		placa("epifita", Vector3(-0.08, -0.05, sin(a) * 0.12), d * l, Vector3(-sin(a), 0, cos(a)) * l * 0.68, (d + Vector3.UP).normalized(), Vector2(0.0, 0.25))


## Cortina de cipó com folha: pende da origem para baixo, em volta de um eixo.
func cortina(n: int, alto: float, larga: float) -> void:
	for i in n:
		var a := PI * i / n + dado.randf_range(-0.25, 0.25)
		var l := Vector3(cos(a), 0, sin(a))
		var frente := Vector3(-l.z, 0, l.x)
		var p := frente * dado.randf_range(-0.4, 0.4) + l * dado.randf_range(-0.3, 0.3)
		var h := alto * dado.randf_range(0.75, 1.1)
		_tom(0.85, 1.25)
		placa("cortina", p + Vector3.UP * 0.1, p + Vector3.DOWN * h + frente * dado.randf_range(-0.2, 0.2), l * larga * 0.5, (frente * 0.6 + Vector3.UP).normalized(), Vector2(0.05, 0.75), true)


## A mesma cortina, presa lá no alto: a origem fica no chão, como em `cipos`.
func cortina_alta() -> void:
	var antes := st
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cortina(2, 4.6, 2.6)
	var malha := st.commit()
	st = antes
	st.append_from(malha, 0, Transform3D(Basis.IDENTITY, Vector3.UP * 8.2))
	for i in 3: # o que as segura sobe até a copa
		var x := Vector3(dado.randf_range(-0.8, 0.8), 0, dado.randf_range(-0.8, 0.8))
		vara(x + Vector3.UP * 7.9, x * 0.6 + Vector3.UP * dado.randf_range(10.5, 12.5), 0.018, 0.018, PAU, 0.02)


## Cipós lenhosos, sem folha: grossos, torcidos, alguns em alça perto do chão. Altura 1 pela escala em Y; em X e Z, metros.
func cipos(n: int, alto: float) -> void:
	for i in n:
		var a := _rumo(i, n, 0.6)
		var fora := Vector3(cos(a), 0, sin(a))
		var topo := fora * dado.randf_range(0.2, 0.6) + Vector3.UP * alto * dado.randf_range(0.75, 1.0)
		var pe := fora.rotated(Vector3.UP, dado.randf_range(-0.9, 0.9)) * dado.randf_range(0.5, 1.9) + Vector3.DOWN * 0.1
		var onda := dado.randf() * TAU
		var forca := dado.randf_range(0.15, 0.55)
		var antes := topo
		var grosso := dado.randf_range(0.012, 0.034)
		var s := dado.randf_range(0.7, 1.15)
		var cor := Color(0.135 * s, 0.112 * s, 0.078 * s, 0.0)
		for k in range(1, 8):
			var t := k / 7.0
			var p := topo.lerp(pe, t) + (fora.cross(Vector3.UP) * sin(t * 6.0 + onda) + fora * cos(t * 4.6 + onda)) * forca * sin(t * PI)
			vara(antes, p, grosso, grosso, cor, 0.25 * sin(t * PI))
			antes = p


# --- beira do rio ---------------------------------------------------------------

## Raízes que o rio descobriu, penduradas da beira do barranco para o lado +Z.
func raizes(n: int, larga: float, alto: float) -> void:
	for i in n:
		var x := (i - (n - 1) * 0.5) * larga * 0.72 + dado.randf_range(-0.2, 0.2)
		var h := alto * dado.randf_range(0.7, 1.15)
		_tom(0.75, 1.1)
		placa("raizes", Vector3(x, 0.10, dado.randf_range(-0.05, 0.1)), Vector3(x + dado.randf_range(-0.1, 0.1), -h, 0.30 + h * 0.45), Vector3(larga * 0.5 * (1.0 if dado.randf() < 0.5 else -1.0), dado.randf_range(-0.08, 0.08), 0), Vector3(0, 0.7, 0.7), Vector2(0.0, 0.05), true)


## Galhada seca presa na beira, meio dentro d'água: galhos de verdade, tortos e abertos, com ramalhada fina entre eles.
func galhada(n: int) -> void:
	for i in n: # a ramalhada, deitada e achatada: em pé, ela pareceria um ninho
		var a := _rumo(i, n, 0.6)
		var l := dado.randf_range(1.0, 1.9)
		var d := Vector3(cos(a), dado.randf_range(0.04, 0.42), sin(a)).normalized()
		_tom(0.26, 0.50)
		placa("galhada", -d * 0.35 + Vector3.DOWN * 0.1, d * l, _lado(d, 1.2) * l * dado.randf_range(0.34, 0.62), (d + Vector3.UP).normalized(), Vector2(0.0, 0.04))
	for i in n + 2:
		var d := Vector3(cos(_rumo(i, n + 2, 0.7)), dado.randf_range(-0.05, 0.55), sin(_rumo(i, n + 2, 0.7))).normalized()
		var s := dado.randf_range(0.5, 1.0)
		var cor := Color(0.155 * s, 0.132 * s, 0.104 * s, 0.0)
		var p := -d * 0.5 + Vector3.DOWN * 0.15
		var grosso := dado.randf_range(0.030, 0.075)
		for k in 3: # torto: cada trecho para um lado, e um ramo em cada nó
			var q := p + d * dado.randf_range(0.45, 0.85)
			vara(p, q, grosso, grosso * 0.72, cor, 0.0, 4)
			grosso *= 0.72
			p = q
			d = (d + Vector3(dado.randf_range(-0.55, 0.55), dado.randf_range(-0.25, 0.45), dado.randf_range(-0.55, 0.55))).normalized()
			vara(p, p + (d + Vector3(dado.randf_range(-0.9, 0.9), 0.35, dado.randf_range(-0.9, 0.9))).normalized() * dado.randf_range(0.35, 0.8), grosso * 0.7, 0.008, cor, 0.0, 3)


## Folha de palmeira seca, caída.
func palha_no_chao() -> void:
	lamina("palha", Vector3.ZERO, 0.0, 1.9, 0.85, 0.26, 0.24, 3, 0.95)


## Folhas mortas deitadas, no chão ou boiando.
func caidas(n: int, raio: float) -> void:
	for i in n:
		var a := dado.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * raio * sqrt(dado.randf()) + Vector3.UP * (0.012 + 0.006 * i)
		var g := dado.randf() * TAU
		var x := Vector3(cos(g), dado.randf_range(-0.03, 0.03), sin(g)) * dado.randf_range(0.42, 0.62)
		_tom(0.6, 1.0)
		placa("folhas_chao", p + Vector3(x.z, 0, -x.x), p - Vector3(x.z, 0, -x.x), x, Vector3.UP, Vector2.ZERO)


# --- copas ----------------------------------------------------------------------

## Copa do dossel (angelim, maçaranduba): o tronco se abre em galhos no alto, e cada um leva a sua moita de folhas.
## A origem é a ponta do tronco. `leve` é a versão de longe: metade dos cartões, maiores.
func copa_alta(galhos: int, por_galho: int, raio: float, qual: Array, leve := false) -> void:
	for i in galhos:
		var a := i * 2.4 + dado.randf_range(-0.25, 0.25)
		var longe := raio * (0.18 if i == 0 else dado.randf_range(0.50, 0.95))
		var ponta := Vector3(cos(a) * longe, dado.randf_range(0.2, 2.2) + 2.2 * (1.0 - longe / raio), sin(a) * longe)
		var joelho := Vector3(ponta.x * 0.42, ponta.y * 0.30 - 0.3, ponta.z * 0.42)
		vara(Vector3.DOWN * dado.randf_range(0.3, 3.4), joelho, 0.115, 0.075, PAU_CLARO, 0.02, 5 if not leve else 3)
		vara(joelho, ponta, 0.075, 0.025, PAU_CLARO, 0.08, 4 if not leve else 3)
		for k in (ceili(por_galho * 0.5) if leve else por_galho): # uma bola achatada de folhas em volta da ponta
			var b := k * 2.4 + i
			var t := (k + 0.5) / por_galho * (2.0 if leve else 1.0)
			var alto := lerpf(-0.75, 1.0, t) # de baixo para cima
			var r := sqrt(1.0 - alto * alto * 0.92) * raio * 0.40 * dado.randf_range(0.6, 1.0)
			var em := ponta + Vector3(cos(b) * r, alto * raio * 0.30, sin(b) * r)
			var d := Vector3(cos(b), alto * 0.8 + dado.randf_range(-0.25, 0.35), sin(b)).normalized()
			var l := dado.randf_range(1.55, 2.20) * (1.38 if leve else 1.0)
			var sombra := 0.62 + 0.46 * smoothstep(-0.8, 0.8, alto)
			_tom(sombra * 0.9, sombra * 1.12)
			cartao(qual[k % qual.size()], em - d * l * 0.40, d * l, _lado(d, 1.2) * l * 0.62, ((em - ponta * 0.6).normalized() + Vector3.UP * 0.9).normalized(), 0.45, Vector2(0.35, 0.9))


## Copa de vara: um punhado de galhos folhudos em volta da ponta.
func copa_fina(n: int) -> void:
	for i in n:
		var t := i / float(n - 1)
		var a := i * 2.4 + dado.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), lerpf(0.0, 1.2, t) + dado.randf_range(-0.35, 0.4), sin(a)).normalized()
		var l := dado.randf_range(1.15, 1.65) * lerpf(1.0, 0.75, t) * (1.0 if n > 10 else 1.3)
		_tom(0.8 * lerpf(0.75, 1.1, t), 1.15 * lerpf(0.75, 1.1, t))
		cartao(["ramo_c", "ramo_d"][i % 2], Vector3.UP * lerpf(-2.2, 0.2, pow(t, 1.4)), d * l, _lado(d, 1.3) * l * 0.56, (d + Vector3.UP * 0.8).normalized(), 0.50, Vector2(0.2, 0.8))


## Copa de beira (ingá, capitari): baixa e larga, caída para o lado -Z, com ramos que chegam perto da água.
func copa_de_beira(n: int, leve := false) -> void:
	for i in 6:
		var a := -PI / 2 + (i - 2.5) * 0.62 + dado.randf_range(-0.2, 0.2)
		var longe := dado.randf_range(2.4, 4.6) * (1.0 - 0.06 * absf(i - 2.5))
		var ponta := Vector3(cos(a) * longe, dado.randf_range(-1.6, 1.2), sin(a) * longe)
		vara(Vector3.DOWN * dado.randf_range(0.5, 1.8), ponta * 0.55 + Vector3.UP * 0.9, 0.085, 0.05, PAU, 0.05, 4 if not leve else 3)
		vara(ponta * 0.55 + Vector3.UP * 0.9, ponta, 0.05, 0.015, PAU, 0.3, 3)
	var m := ceili(n * 0.55) if leve else n
	for i in m:
		var a := i * 2.4
		var r := sqrt((i + 0.5) / m) * 4.1
		var em := Vector3(cos(a) * r * 0.95, 0, sin(a) * r - 1.5)
		em.y = 1.9 - r * r * 0.075 - maxf(0.0, -em.z - 2.0) * 0.50 + dado.randf_range(-1.9, 0.4)
		var d := Vector3(cos(a), dado.randf_range(-0.55, 0.45), sin(a) - 0.35).normalized()
		var l := dado.randf_range(1.45, 2.10) * (1.38 if leve else 1.0)
		_tom(0.78, 1.15)
		cartao(["ramo_c", "ramo_d", "ramo_d"][i % 3], em - d * l * 0.4, d * l, _lado(d, 1.1) * l * 0.60, (em.normalized() + Vector3.UP * 1.2).normalized(), 0.55, Vector2(0.35, 0.95))


## Paxiúba: palmeira em cima de um feixe de raízes de escora; folhas poucas, largas, e a saia seca embaixo.
func paxiuba() -> void:
	var h := 9.5
	var torta := Vector3(dado.randf_range(-0.3, 0.3), 0, dado.randf_range(-0.3, 0.3))
	var em := func(t: float) -> Vector3: return torta * t * t + Vector3.UP * lerpf(1.55, h, t)
	for i in 9:
		var a := _rumo(i, 9, 0.2)
		var fora := Vector3(cos(a), 0, sin(a))
		var meio := fora * dado.randf_range(0.26, 0.42) + Vector3.UP * dado.randf_range(0.7, 1.0)
		vara(Vector3.UP * dado.randf_range(1.5, 2.0) + fora * 0.05, meio, 0.036, 0.034, Color(0.175, 0.135, 0.095, 0.0), 0.0, 4)
		vara(meio, fora * dado.randf_range(0.55, 0.85) + Vector3.DOWN * 0.15, 0.034, 0.028, Color(0.120, 0.092, 0.066, 0.0), 0.0, 4)
	for k in 4:
		vara(em.call(k / 4.0), em.call((k + 1) / 4.0), lerpf(0.095, 0.075, k / 4.0), lerpf(0.095, 0.075, (k + 1) / 4.0), Color(0.195, 0.180, 0.145, 0.0), 0.04 * k, 6)
	var topo: Vector3 = em.call(1.0)
	vara(topo, topo + Vector3.UP * 0.9, 0.085, 0.05, VERDE, 0.15, 5) # palmito
	for i in 9:
		lamina("palma", topo + Vector3.UP * 0.8, _rumo(i, 9, 0.2), dado.randf_range(2.1, 2.7), 1.25, dado.randf_range(0.7, 1.9), dado.randf_range(1.7, 2.4), 4, dado.randf_range(0.85, 1.15))
	for i in 3:
		lamina("palha", topo + Vector3.UP * 0.3, dado.randf() * TAU, 0.8, 0.8, -0.2, 1.9, 2, 0.8)
