extends RefCounted
## Garimpo de barranco: a cava com a parede de terra, a poça amarela, a dala e três motobombas; do outro lado,
## o barraco do dono, a cantina e as moradas de lona. As chaves estão explicadas em LEIA-ME.md e em comando.gd.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(-10.6, 6.2), "fire": Vector2(3.4, 9.0), "palisades": false,
	"objetos": [
		["barranco", -10.5, -16.5, 0.45], ["poca", -7.5, -10.0, 0.3], ["dala", 5.5, -13.5, 0.15], ["rejeito", 14.5, -13.5, 0.7], ["rejeito", -16.5, -7.0, 1.3],
		["barraco_tabua", -10.5, 6.5, 1.57], ["cantina", 8.5, 4.6, -1.57], ["rancho_palha", 12.5, 13.0, -0.6], ["barraco_lona", -8.0, 14.6, 0.35], ["barraco_lona", -16.2, 12.0, 1.0], ["barraco_lona", 17.0, 5.5, -1.4],
		["mesa_ouro", -4.6, 2.6, 1.4], ["carotes", 6.4, -8.6, 0.5], ["mangotes", -1.6, -17.0, 0.2], ["varal", -4.8, 19.9, 0.05], ["poca", 9.4, -17.6, 0.2],
	],
	"lamps": [[-10.4, 6.4, 1.9, 6.0], [8.6, 4.8, 1.9, 6.0]],
	"alvos": [["motobomba", -2.6, -8.6, 0.5], ["motobomba", -13.6, -4.4, 1.2], ["motobomba", 13.4, -1.6, -0.3]],
	"ammo": [Vector2(4.2, 1.6), Vector2(-6.2, -1.6)],
	"depots": [Vector2(17.0, 0.6), Vector2(-17.4, 6.0), Vector2(0.4, -12.6)],
	"samples": [[5.0, 13.0, 0.5], [-14.0, 1.4, 1.9]],
	"crates": [[5.8, 7.6, 0.3], [-5.6, 9.2, 0.7]], "sandbags": [[-7.6, 18.4, 0.3], [5.4, 18.4, -0.1]],
	"guards": [
		[Vector2(-2.5, 16), Vector2(6, 16), Vector2(-3, 11)], [Vector2(1.2, 7.4)], [Vector2(5.6, 10.0)], [Vector2(-6.8, 6.2)],
		[Vector2(11, 1), Vector2(18, -4), Vector2(9.5, -9.5)], [Vector2(-9.5, 0.6), Vector2(-17.5, 2.4), Vector2(-12.6, -9.6)], [Vector2(1.6, -15.6), Vector2(-4.6, -12.8)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(-1.4, 4.6), Vector2(-6.4, 0.6)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
