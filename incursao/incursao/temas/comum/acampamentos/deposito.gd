extends RefCounted
## Depósito da droga: a carga prensada em pilhas, debaixo de rede camuflada e lona, com barcos prontos para sair e uma
## torre de vigia na entrada.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(1.0, -9.6), "fire": Vector2(-3.4, 7.4), "palisades": true,
	"objetos": [
		["barraco_tabua", 0.6, -10.0, 0.0], ["rede_camuflada", -10.4, -2.6, 0.1], ["rede_camuflada", 9.6, 6.4, -0.3], ["fardos", -11.8, -4.4, 0.2], ["fardos", -9.0, -4.6, -0.1], ["fardos", -12.0, -1.0, 1.5], ["fardos", 8.0, 4.6, 0.3], ["fardos", 11.0, 6.4, -0.4],
		["torre_vigia", 5.6, 16.4, 0.3], ["voadeira", 16.0, 2.6, 0.3], ["voadeira", -8.0, -14.6, 1.3], ["barraco_lona", -9.6, 13.0, 0.5], ["barraco_lona", -16.4, 7.4, 1.2], ["barraco_lona", 14.0, 13.6, -0.8], ["prensa", 5.0, -5.0, 0.2],
		["tambores", -5.2, -8.8, 0.5], ["carotes", 13.4, -1.6, 0.8], ["varal", -16.0, 13.6, 0.9], ["mesa_radio", -0.4, -11.4, 0.0],
	],
	"lamps": [[0.6, -9.8, 1.9, 6.0], [9.6, 6.4, 2.0, 7.0]],
	"ammo": [Vector2(3.8, 1.6), Vector2(-5.6, 1.8)],
	"depots": [Vector2(16.6, 7.8), Vector2(-14.6, -9.0), Vector2(4.6, -16.0)],
	"samples": [[8.6, 11.4, 0.5], [-13.4, -12.4, 1.9]],
	"crates": [[4.6, 8.4, 0.2], [-6.4, 9.6, 0.9]], "sandbags": [[-5.8, 18.6, 0.1], [5.4, 20.6, -0.1]],
	"guards": [
		[Vector2(-2.6, 16), Vector2(2.2, 14), Vector2(-3.4, 11)], [Vector2(-1.0, 6.4)], [Vector2(-5.6, 6.2)], [Vector2(0.8, -5.6)],
		[Vector2(11, 0.6), Vector2(17.6, -2), Vector2(9, -7)], [Vector2(-6, -1.6), Vector2(-17.4, 2.6), Vector2(-13.6, -7.4)], [Vector2(6.8, -11.6), Vector2(-3.6, -14.6)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(1.6, 1.4), Vector2(-4.0, -4.6)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
