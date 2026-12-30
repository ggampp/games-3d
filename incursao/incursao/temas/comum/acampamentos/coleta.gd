extends RefCounted
## Laboratório de biopirata: a estufa branca, a bancada de coleta, a estante de terrários e o canteiro de mudas tiradas
## da mata. Tudo limpo e caro, no meio do mato.

const ACAMPAMENTO := {
	"casa": "na tenda branca", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(-9.0, -7.0), "fire": Vector2(3.8, 9.0), "palisades": true,
	"objetos": [
		["tenda_lab", -9.6, -7.6, -0.9], ["tenda_lab", 9.6, -9.0, -2.2], ["bancada_lab", -9.8, -8.6, 0.67], ["bancada_lab", 5.0, -4.6, 0.3], ["bancada_lab", 11.0, -9.8, 0.94], ["terrarios", 1.6, -12.4, 0.0], ["terrarios", 4.0, -12.0, -0.25],
		["mudas", -11.6, 4.6, 1.3], ["mudas", -8.8, 6.6, 1.3], ["mudas", 11.0, 4.0, -1.2], ["barraca_domo", 13.4, 11.4, -0.8], ["barraca_domo", 5.8, 15.8, -0.2], ["barraca_domo", -9.4, 14.4, 0.6], ["tenda_lona", -16.2, -4.4, 1.5],
		["antena", 16.6, 2.0, 0.6], ["gerador", 5.4, -16.2, 0.2], ["carotes", 7.8, -16.4, 0.5], ["caixotes_bicho", -4.8, -12.6, 0.4], ["kit_expedicao", 7.0, 9.6, 0.4],
	],
	"lamps": [[-9.6, -7.6, 2.0, 7.0], [9.6, -9.0, 2.0, 7.0]],
	"ammo": [Vector2(4.2, 1.2), Vector2(-5.2, -1.4)],
	"depots": [Vector2(16.8, 6.4), Vector2(-14.6, -12.6), Vector2(0.6, -17.0)],
	"samples": [[8.0, 0.6, 0.5], [-5.0, 10.4, 1.9]],
	"crates": [[3.0, 4.0, 0.2]], "sandbags": [[-5.8, 19, 0.1], [5.4, 19.8, -0.1]],
	"guards": [
		[Vector2(-2.6, 15.4), Vector2(2.2, 13), Vector2(-2.6, 8)], [Vector2(1.6, 7.6)], [Vector2(5.6, 11.4)], [Vector2(-6.0, -4.6)],
		[Vector2(12, 0.6), Vector2(17.4, -4), Vector2(12, -5)], [Vector2(-12.4, 0.4), Vector2(-16, 6.4), Vector2(-12.4, -3.6)], [Vector2(2.6, -14.8), Vector2(-1.4, -9.4)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(0.6, 0.2), Vector2(-1.4, -5.4)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
