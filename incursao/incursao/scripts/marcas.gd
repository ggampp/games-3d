extends RefCounted
## Marca de bala: um desenho para cada material, todos em uma folha só (art/marcas/folha.webp e folha_n.webp).
## Quem põe a marca é Breakables._mark. O desenho, com fundo de verdade e borda que pega luz, está em shaders/marca.gdshader.
## A folha tem 4 colunas, na ordem de NOMES. No relevo, o alfa é a altura: por isso a importação dele não é a de mapa normal.

const NOMES := ["madeira", "casca", "lata", "aco", "tijolo", "pedra", "terra", "saco", "borracha", "vidro", "esmalte", "barro", "lona", "capim"]
## Lado do desenho em metros, do menor ao maior; quanto ele afunda, em partes do lado; e como gira:
## "livre", "veio" (a lasca segue a fibra) ou "pe" (em pé: a areia escorre para baixo).
const JEITO := {
	"madeira": [0.17, 0.26, 0.10, "veio"], "casca": [0.13, 0.20, 0.12, "pe"], "lata": [0.075, 0.10, 0.10, "livre"], "aco": [0.07, 0.10, 0.03, "livre"],
	"tijolo": [0.11, 0.17, 0.16, "livre"], "pedra": [0.12, 0.20, 0.10, "livre"], "terra": [0.20, 0.32, 0.10, "livre"], "saco": [0.10, 0.15, 0.07, "pe"],
	"borracha": [0.065, 0.09, 0.05, "livre"], "vidro": [0.26, 0.40, 0.0, "livre"], "esmalte": [0.08, 0.12, 0.09, "livre"], "barro": [0.11, 0.16, 0.12, "livre"],
	"lona": [0.09, 0.13, 0.03, "livre"], "capim": [0.26, 0.38, 0.08, "livre"]}
## Por modelo e, sem ele, pelo tipo em Breakables.KINDS; o que falta cai no som do material.
const DE := {
	"arvore": "casca", "toco": "casca", "tora": "casca", "tronco": "casca", "palicada": "casca", "tijolos": "tijolo", "pedra": "pedra", "sacos": "saco", "pneus": "borracha",
	"geladeira": "esmalte", "vaso": "barro", "lona": "lona", "aco": "aco", "escavadeira": "aco", "manequim": "saco", "papel": "lona", "terra": "terra", "fogueira": "pedra",
	"bau_municao": "lata", "caixa_reforcada": "lata", "suprimentos": "lata", "estante": "lata", "carga": "lona", "estante_lab": "lona", "beliche": "lata", "beliche_velho": "lata", "cama_ferro": "lata"}
## Os objetos de acampamento usam todos o mesmo atlas: o ladrilho em que a bala bate diz do que aquilo é feito.
## Na ordem de models/fontes/campo_inimigo/ladrilhos.py; vazio não guarda furo (palha, água, corda, carvão).
const LADRILHO := ["madeira", "madeira", "casca", "", "", "lata", "lata", "terra", "terra", "saco", "lona", "", "", "", "lona", "lona", "lona", "lona", "lona",
	"borracha", "borracha", "borracha", "lata", "lata", "lata", "lata", "lata", "borracha", "lona", "vidro", "", "lata", "lona", "", "terra", "madeira", "lata", "vidro", "lona", "lona", "terra", "tijolo", "terra"]
const SOM := {"madeira": "madeira", "metal": "lata", "aco": "aco", "pedra": "pedra", "terra": "terra", "borracha": "borracha", "barro": "barro", "vidro": "vidro", "palha": "saco", "lata": "lata"}
const DEITADO := ["tronco", "tora"] ## a fibra segue o comprimento, e não a altura
const EM_PE := ["palicada", "torre", "mastro", "ponte"]


static var _faces := {} ## malha -> [índices, uv]


## `there`: onde a bala tocou a malha (Breakables._touch); vazio no chão e nas árvores.
static func qual(rec: Dictionary, look: Dictionary, at: Vector3, there := {}) -> String:
	if rec.is_empty(): # o chão
		var piso: String = Game.world.floor_of(at) if Game.world and Game.world.has_method("floor_of") else "terra"
		return "terra" if piso == "terra" else "capim"
	if there and int(there.face) >= 0 and Campo.has(rec.get("model", "")):
		return LADRILHO[_ladrilho(there.mi.mesh, there.face)]
	var m: String = DE.get(rec.get("model", ""), DE.get(rec.kind, ""))
	return m if m else SOM.get(look.snd, "madeira")


## Qual dos 44 ladrilhos do atlas pinta este triângulo.
static func _ladrilho(mesh: Mesh, face: int) -> int:
	if not _faces.has(mesh):
		var a := mesh.surface_get_arrays(0)
		_faces[mesh] = [a[Mesh.ARRAY_INDEX], a[Mesh.ARRAY_TEX_UV]]
	var ix: PackedInt32Array = _faces[mesh][0]
	var uv: PackedVector2Array = _faces[mesh][1]
	var q := (uv[ix[face * 3]] + uv[ix[face * 3 + 1]] + uv[ix[face * 3 + 2]]) / 3.0
	return clampi(int(q.y * 11.0), 0, 10) * 4 + clampi(int(q.x * 4.0), 0, 3)


## Os lados do desenho sobre a superfície. `giro` é sorteado, de 0 a 1.
static func base(nome: String, rec: Dictionary, normal: Vector3, giro: float) -> Basis:
	var cima := Vector3.UP - normal * normal.y
	if cima.length() < 0.2:
		cima = Vector3.RIGHT - normal * normal.x
	cima = cima.normalized()
	var jeito: String = JEITO[nome][3]
	var x := cima.cross(normal)
	if jeito == "livre":
		return Basis(x, cima, normal).rotated(normal, giro * TAU)
	var kind: String = rec.get("kind", "")
	if jeito == "veio": # no desenho, a fibra corre de lado
		if kind in EM_PE:
			x = cima
		var b := Basis(x, normal.cross(x), normal)
		return b.rotated(normal, (giro - 0.5) * 0.16 + (PI if giro > 0.5 else 0.0))
	if kind in DEITADO and is_instance_valid(rec.get("node")): # casca de tronco caído: o desenho acompanha o tronco
		var eixo: Vector3 = (rec.node as Node3D).global_basis.x.normalized()
		eixo = eixo - normal * eixo.dot(normal)
		if eixo.length() > 0.3:
			cima = eixo.normalized()
			x = cima.cross(normal)
	return Basis(x, cima, normal).rotated(normal, (giro - 0.5) * 0.35)


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/marca.gdshader")
	m.set_shader_parameter("folha", load("res://art/marcas/folha.webp"))
	m.set_shader_parameter("relevo", load("res://art/marcas/folha_n.webp"))
	m.set_shader_parameter("degraus", 0 if Options.touch else 8) # no celular o furo é só pintado
	return m
