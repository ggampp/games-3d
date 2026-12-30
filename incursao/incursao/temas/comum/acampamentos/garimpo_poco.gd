extends RefCounted
## Garimpo de poço: três bocas de poço com sarilho entre montes de barro, e a cantina no meio, que anota tudo.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(0.4, -8.4), "fire": Vector2(-3.6, 6.4), "palisades": false,
	"objetos": [
		["barraco_tabua", 0.0, -8.8, 0.0], ["cantina", 9.2, 1.6, -1.3], ["poco", -10.6, -8.6, 0.5], ["poco", -11.4, 7.6, 1.2], ["poco", 9.0, -14.6, -0.3],
		["barraco_lona", 6.0, 13.8, -0.25], ["barraco_lona", 14.6, 9.6, -1.0], ["barraco_lona", -7.6, 16.4, 0.4], ["barraco_lona", -16.6, -4.4, 1.5], ["rancho_palha", -4.0, -16.4, 0.1],
		["rejeito", -15.6, -14.0, 0.8], ["rejeito", 16.6, -1.2, 1.4], ["rejeito", -15.4, 14.6, -0.6], ["mesa_ouro", 5.4, -5.6, 0.3], ["mangotes", 14.6, -14.0, 0.7], ["varal", 12.4, 16.0, -0.7], ["carotes", 5.0, 6.8, 0.4],
	],
	"lamps": [[0.0, -8.6, 1.9, 6.0], [9.0, 1.8, 1.9, 6.0]],
	"alvos": [["motobomba", -6.0, -6.2, 1.3], ["motobomba", -14.0, 3.4, 0.2], ["motobomba", 12.8, -9.8, 0.4]],
	"ammo": [Vector2(4.4, 3.0), Vector2(-7.0, 0.8)],
	"depots": [Vector2(17.4, 4.0), Vector2(-8.6, 12.0), Vector2(2.6, -14.0)],
	"samples": [[8.4, 7.4, 0.5], [-6.6, -11.4, 1.9]],
	"crates": [[4.2, -2.4, 0.2], [-8.6, 3.2, 0.6]], "sandbags": [[-4.4, 20.2, 0.1], [5.6, 19.0, -0.1]],
	"guards": [
		[Vector2(-2.6, 16), Vector2(2, 18), Vector2(-3, 10)], [Vector2(-1.2, 5.0)], [Vector2(-6.0, 8.2)], [Vector2(0.4, -4.6)],
		[Vector2(11, 6), Vector2(18, 1.6), Vector2(14, -6)], [Vector2(-9.5, 0.4), Vector2(-15.4, 8.6), Vector2(-13.4, -4.6)], [Vector2(4.6, -17.2), Vector2(-9, -15)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(1.6, 0.4), Vector2(-4.4, -2.4)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
