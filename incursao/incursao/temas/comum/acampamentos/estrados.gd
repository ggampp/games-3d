extends RefCounted
## Acampamento da cheia: piso de vara e lona verde, rede de dormir, isopor e madeira tirada pela água.

const ACAMPAMENTO := {
	"casa": "no estrado dos fundos", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(0.4, -9.2), "fire": Vector2(4.6, 7.0), "palisades": true,
	"objetos": [
		["estrado", 0.0, -9.6, 0.0], ["estrado", -9.4, -2.6, 0.7], ["estrado", 9.8, 2.6, -1.2], ["estrado", -8.6, 11.8, 0.4], ["rancho_palha", 9.6, 12.8, -0.5], ["voadeira", 15.8, -0.6, 0.4], ["voadeira", -14.6, 4.6, 1.0], ["voadeira", -7.6, -15.2, 1.4],
		["toras", 10.6, -10.6, 0.7], ["tabuas", 5.4, -4.6, 0.3], ["tabuas", -14.8, -8.8, 1.0], ["carotes", 4.2, -14.8, 0.4], ["mesa_caca", -4.4, 3.4, 1.2], ["varal", -15.0, 12.4, 0.8], ["mangotes", 16.0, 7.0, 0.4],
	],
	"lamps": [[0.0, -9.4, 2.0, 7.0], [9.8, 2.6, 2.0, 7.0]],
	"ammo": [Vector2(3.6, 1.0), Vector2(-4.4, -5.6)],
	"depots": [Vector2(16.6, 11.0), Vector2(-13.6, -12.6), Vector2(5.4, -10.0)],
	"samples": [[4.6, 11.6, 0.5], [-13.4, 0.8, 1.9]],
	"crates": [[-4.2, 8.0, 0.2], [2.8, 4.0, 0.5]], "sandbags": [[-5.8, 18.8, 0.1], [5.2, 19.2, -0.1]],
	"guards": [
		[Vector2(-2.6, 15.6), Vector2(2.4, 15), Vector2(-2.2, 7)], [Vector2(2.4, 7.4)], [Vector2(5.0, 9.4)], [Vector2(0.4, -5.6)],
		[Vector2(12.4, -2.4), Vector2(15.4, 4.4), Vector2(11, -6.6)], [Vector2(-7.4, 1.6), Vector2(-17.2, 1), Vector2(-12.6, -5.4)], [Vector2(1.6, -16), Vector2(-4.8, -12.6)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(1.0, 0.6), Vector2(-3.6, -1.0)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
