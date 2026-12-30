extends RefCounted
## Pista clandestina: o monomotor sem matrícula escondido na beira da clareira, o combustível dele e a carga à espera.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(-10.4, 5.4), "fire": Vector2(4.2, 10.4), "palisades": false,
	"objetos": [
		["monomotor", 1.4, -11.6, 0.35], ["barraco_tabua", -10.4, 5.8, 1.57], ["antena", -14.6, 10.8, 0.4], ["rancho_palha", 11.0, 9.4, -1.0], ["tenda_lona", -9.0, 14.6, 0.4], ["barraco_lona", 6.4, 17.2, -0.2], ["barraco_lona", 17.6, 3.0, -1.5],
		["fardos", -7.4, -5.2, 0.3], ["fardos", -10.2, -6.6, 1.0], ["fardos", 8.0, -4.0, -0.2], ["tambores", 13.0, -13.0, 0.4], ["carotes", 6.8, -7.0, 0.9], ["gerador", -16.4, 4.6, 1.2], ["mesa_radio", -12.0, 4.0, 1.57], ["torre_vigia", -15.2, -9.6, 0.8],
	],
	"lamps": [[-10.4, 5.8, 1.9, 6.0], [2.2, -5.4, 2.2, 7.0]],
	"ammo": [Vector2(4.6, 1.6), Vector2(-5.0, 1.0)],
	"depots": [Vector2(13.6, 1.6), Vector2(-7.4, -13.4), Vector2(9.0, -10.4)],
	"samples": [[5.6, 5.6, 0.5], [-13.6, -2.6, 1.9]],
	"crates": [[-5.0, 9.4, 0.2], [2.4, 5.2, 0.7]], "sandbags": [[-5.8, 19.6, 0.1], [17.8, -4.6, 0.9], [-19.2, 3.4, 1.5]],
	"guards": [
		[Vector2(-2.6, 16), Vector2(1.8, 16), Vector2(-3, 11)], [Vector2(2.0, 8.6)], [Vector2(6.2, 12.4)], [Vector2(-6.6, 5.4)],
		[Vector2(11.6, -1.6), Vector2(18, -1), Vector2(12, -9)], [Vector2(-9.6, -1), Vector2(-17.4, -4), Vector2(-11, -10.6)], [Vector2(6.8, -16.8), Vector2(-5.4, -10)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(0.4, 2.6), Vector2(-3.4, -3.4)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
