extends RefCounted
## Cativeiro do tráfico de animais: viveiro, jaula e pilha de gaiolas com bicho vivo dentro, os caixotes furados da viagem
## e o barracão de palha de quem cuida. `gaiolas`: modelo, x, z, giro, espécie (Bicho.SPECIES) e quantos.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(0.4, -10.4), "fire": Vector2(4.4, 8.4), "palisades": false,
	"objetos": [
		["barraco_tabua", 0.0, -10.8, 0.0], ["rancho_palha", 10.8, 11.4, -0.8], ["caixotes_bicho", 6.0, -9.2, 0.3], ["caixotes_bicho", 9.6, -5.0, 1.1], ["caixotes_bicho", -6.0, -7.6, -0.5], ["caixotes_bicho", 4.6, 2.2, 0.2], ["tanque_bicho", -9.4, 13.4, 0.4],
		["mesa_caca", 14.6, 4.6, -1.5], ["gaiolas", 11.4, 0.4, 0.4], ["barraco_lona", -14.8, 8.8, 1.2], ["barraco_lona", 16.0, -1.6, -1.6], ["barraco_lona", -4.6, 18.4, 0.1], ["varal", -16.0, 2.4, 1.5], ["carotes", 4.0, -14.4, 0.4], ["gerador", -4.4, -14.6, 0.2],
	],
	"gaiolas": [["viveiro", -8.8, 2.6, 0.9, "arara", 3], ["jaula", 8.8, -12.6, -2.2, "jaguatirica", 1], ["viveiro", -12.4, -9.4, 0.7, "cheiro", 3]],
	"lamps": [[0.0, -10.6, 1.9, 6.0], [10.8, 11.4, 2.1, 7.0]],
	"ammo": [Vector2(3.2, -4.4), Vector2(-5.2, 7.6)],
	"depots": [Vector2(17.0, 8.6), Vector2(-16.8, -4.0), Vector2(-8.6, -16.0)],
	"samples": [[5.8, 14.6, 0.5], [-10.4, -3.8, 1.9]],
	"crates": [[-4.6, 11.6, 0.2]], "sandbags": [[5.4, 19.0, -0.1], [-19.4, 6.0, 1.4]],
	"guards": [
		[Vector2(-1.6, 14.6), Vector2(3.6, 15.8), Vector2(-3, 9)], [Vector2(2.4, 6.6)], [Vector2(6.6, 8.6)], [Vector2(0.4, -6.4)],
		[Vector2(12, 3), Vector2(12.6, -4), Vector2(9, -7.4)], [Vector2(-6.2, -0.6), Vector2(-17.6, -0.8), Vector2(-10, 6.6)], [Vector2(3.6, -17), Vector2(-8.6, -12.6)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(0.6, 0.4), Vector2(-3.6, -3.6)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
