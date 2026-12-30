class_name Campo
extends RefCounted
## Os objetos dos acampamentos inimigos, modelados por fichas (models/fontes/campo_inimigo/). Todos usam o mesmo
## material: um atlas de 32 texturas. As caixas de colisão vêm da ficha, por objetos.json.

const HOME := "res://models/campo/"
## Como cada um reage a tiro e explosão (Breakables.KINDS). Quem não está aqui não quebra: monte de terra, pilha de tora.
const KIND := {
	"barraco_lona": "lona", "cantina": "lona", "estrado": "lona", "secador": "lona", "tenda_lab": "lona", "rede_camuflada": "lona", "mudas": "lona", "poco": "lona",
	"rancho_palha": "palhoca", "barraco_tabua": "palhoca", "viveiro": "palhoca", "serraria": "palhoca",
	"motobomba": "maquina", "draga": "maquina", "monomotor": "maquina", "prensa": "maquina", "jaula": "maquina", "voadeira": "maquina", "tacho": "maquina",
	"dala": "madeirame", "torre_vigia": "torre", "peles": "lona", "tanque_bicho": "madeirame", "tanque_folha": "madeirame", "antena": "mastro", "varal": "lona", "mangotes": "madeirame", "toras": "pilha",
	"caixotes_bicho": "material", "gaiolas": "material", "fardos": "material", "sacos_carvao": "material", "carotes": "material", "mesa_ouro": "material", "mesa_caca": "material",
	"bancada_lab": "material", "terrarios": "material", "tabuas": "material", "tambores": "material",
}
## Firmes e de topo reto: dá para passar por cima.
const FIRM := ["fardos", "caixotes_bicho", "sacos_carvao", "tabuas", "carotes", "tanque_bicho", "tanque_folha"]
## Onde o bicho preso fica e a porta que se abre: modelo, lugar da dobradiça, giro e subida.
const CAGES := {
	"viveiro": {"spots": [Vector3(-0.5, 1.50, -0.15), Vector3(0.55, 1.52, -0.12), Vector3(-0.85, 1.02, 0.3)], "floor": [Vector3(0.3, 0.05, 0.1), Vector3(-0.8, 0.05, 0.4), Vector3(0.9, 0.05, -0.5)], "door": "porta_viveiro", "hinge": Vector3(0.21, 0.2, 1.13), "swing": -1.9},
	"jaula": {"spots": [Vector3(-0.05, 0.27, 0)], "floor": [Vector3(-0.05, 0.27, 0)], "door": "porta_jaula", "hinge": Vector3(0.95, 0.22, 0), "lift": 0.86},
	"gaiolas": {"spots": [Vector3(-0.72, 0.34, 0), Vector3(0.10, 0.88, 0), Vector3(0.30, 1.38, 0)], "floor": [Vector3(-0.02, 0.15, 0)]},
}

static var _info := {}
static var _skin: StandardMaterial3D


static func info(id: String) -> Dictionary:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string(HOME + "objetos.json"))
	return _info.get(id, {})


static func has(id: String) -> bool:
	return not info(id).is_empty()


## Um material só para todos: a placa troca menos de estado, e a chuva molha de uma vez.
static func skin() -> StandardMaterial3D:
	if _skin == null:
		_skin = StandardMaterial3D.new()
		_skin.albedo_texture = load(HOME + "atlas.webp")
		_skin.vertex_color_use_as_albedo = true
		_skin.albedo_color = Color(1.22, 1.22, 1.22) # a sombra dos cantos e a sujeira escurecem
		_skin.metallic_specular = 0.3 # lona e tábua não espelham o céu
		_skin.normal_enabled = true
		_skin.normal_texture = load(HOME + "atlas_n.webp")
		_skin.roughness_texture = load(HOME + "atlas_orm.webp")
		_skin.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		_skin.metallic_texture = _skin.roughness_texture
		_skin.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		_skin.metallic = 1.0
		# manchas de água, lama e fuligem por cima de tudo, em outra escala: escondem a repetição do ladrilho
		_skin.ao_enabled = true
		_skin.ao_texture = load(HOME + "sujeira.webp")
		_skin.ao_on_uv2 = true
		_skin.ao_light_affect = 1.0
		_skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _skin


static func model(id: String) -> Node3D:
	var n: Node3D = (load(HOME + id + ".glb") as PackedScene).instantiate()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		m.set_surface_override_material(0, skin())
		if m.name.begins_with("miudo"): # prego, arame, amarração, franja: de longe não se notam, e são metade dos triângulos
			m.visibility_range_end = 24.0
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Metade do tamanho no chão (x, z) e a altura.
static func reach(id: String) -> Vector3:
	var d := info(id)
	return Vector3(maxf(absf(d.de[0]), absf(d.ate[0])), d.ate[1], maxf(absf(d.de[2]), absf(d.ate[2])))


## Raio que o corpo dele ocupa no chão, pelas caixas sólidas.
static func girth(id: String) -> float:
	var r := 0.0
	for c: Array in info(id).caixas:
		if c[0] != "tiro" and float(c[2][1]) - float(c[1][1]) * 0.5 < 1.6:
			r = maxf(r, Vector2(absf(c[2][0]) + float(c[1][0]) * 0.5, absf(c[2][2]) + float(c[1][2]) * 0.5).length())
	return r


## As caixas de um tipo ("solido", "caminho" ou "tiro"), em um corpo só.
static func body(id: String, kind: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_mask = 0
	for c: Array in info(id).caixas:
		if c[0] == kind:
			var s := BoxShape3D.new()
			s.size = Vector3(c[1][0], c[1][1], c[1][2])
			var cs := CollisionShape3D.new()
			cs.shape = s
			var m: Array = c[3]
			cs.transform = Transform3D(Basis(Vector3(m[0], m[1], m[2]), Vector3(m[3], m[4], m[5]), Vector3(m[6], m[7], m[8])).orthonormalized(), Vector3(c[2][0], c[2][1], c[2][2]))
			b.add_child(cs)
	return b
