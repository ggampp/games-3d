extends RefCounted
## Laboratório de droga: três pontos de refino debaixo de rede camuflada, os tanques de folha de molho, o secador,
## a prensa e a carga pronta. Só o barraco do químico tem parede.

const ACAMPAMENTO := {
	"casa": "no barraco de tábua", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(-10.4, -8.2), "fire": Vector2(4.6, 11.6), "palisades": false,
	"objetos": [
		["rede_camuflada", -9.0, 2.8, 0.25], ["rede_camuflada", 6.8, -9.4, -0.15], ["tanque_folha", -13.8, 12.2, 0.5], ["tanque_folha", -8.6, 14.8, 0.15], ["secador", 9.4, 3.4, -1.5], ["prensa", 13.6, 6.6, -1.4],
		["fardos", 5.2, 5.6, 0.3], ["fardos", 14.8, 0.6, 1.2], ["barraco_tabua", -10.6, -8.6, 0.8], ["barraco_lona", 13.4, 13.2, -0.7], ["barraco_lona", 5.4, 17.0, -0.2], ["barraco_lona", -17.0, -4.4, 1.5],
		["tambores", -4.4, -5.2, 0.4], ["tambores", 11.6, -13.8, 0.6], ["tambores", -14.4, 6.6, 1.4], ["carotes", 0.6, -13.6, 0.2], ["gerador", -2.6, -16.4, 0.3], ["mesa_radio", -12.4, -9.4, 0.8],
	],
	"lamps": [[9.4, 3.4, 1.7, 7.0], [-10.6, -8.6, 1.9, 6.0], [6.8, -9.4, 2.0, 6.0]],
	"alvos": [["tacho", -10.0, 0.2, 0.3], ["tacho", 5.0, -10.2, -0.3], ["tacho", -7.4, 5.6, 1.9]],
	"ammo": [Vector2(3.0, -4.6), Vector2(-4.0, 9.4)],
	"depots": [Vector2(17.0, 5.0), Vector2(-15.4, -10.6), Vector2(4.6, -16.6)],
	"samples": [[9.0, 9.4, 0.5], [-4.8, -11.4, 1.9]],
	"crates": [[2.8, 1.4, 0.2], [-3.4, 13.0, 0.5]], "sandbags": [[-5.6, 20.6, 0.1], [17.6, -4.2, 1.2]],
	"guards": [
		[Vector2(-2.6, 16), Vector2(1.6, 18), Vector2(-3, 11)], [Vector2(2.6, 10.2)], [Vector2(6.6, 8.8)], [Vector2(-6.6, -5.0)],
		[Vector2(12.4, -2.4), Vector2(17.4, 9), Vector2(11, -7)], [Vector2(-12.6, -2.6), Vector2(-17.4, 8.6), Vector2(-6.4, -12.6)], [Vector2(6.8, -5.4), Vector2(-0.6, -9.4)],
	],
	"sidearms": [1, 2, 3, 6], "boss": 3, "boss_walk": [Vector2(1.0, -1.4), Vector2(-1.4, 6.6)], "elite": {0: 0, 3: 1, 4: 1, 5: 0},
}
