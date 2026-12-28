extends RefCounted
## A planta de uma base: a da Base Harpia, que vale para toda base sem planta própria. Um tema dá as suas em
## temas/<tema>/plantas.gd, com o `id` da base; o que elas não dizem vem daqui.
## Metros, com o meio do pátio em 0, 0; x cresce para o leste e z para o sul. Lugares são [x, z] ou [x, z, giro];
## com giro 0, a frente de cada coisa fica para o sul. `res://tests/plantas.tscn` confere e fotografa todas.

const PLANTA := {
	"half": [33.0, 33.0], ## metade da largura e do comprimento
	"corner": 33.0, ## raio dos cantos; igual à metade, a base é redonda
	"fence": "estacas", ## estacas, palicada, arame ou cestos
	"gates": [[0.0, 32.4, 0.0, 3.24]], ## lugar, giro (para fora; 0 é o sul) e meia largura
	"roads": [], ## caminhos de terra que saem dos portões: [x, z, x, z]
	"start": [1.5, 11.0, 0.0], ## onde o jogador começa, e para onde olha
	"table": [0.0, -7.5, 0.0], ## mesa do mapa
	"command": ["tenda_camuflada", 10.5, 5.9], ## tenda atrás da mesa, a que distância dela, e a da placa
	"flag": [5.6, -10.5],
	"armory": [-13.0, -3.0, 0.0],
	"depot": true, ## prateleiras e caixas atrás do arsenal
	"pad": [14.5, -5.0, 0.42], ## pouso: a porta do helicóptero fica do lado oeste, e a cauda para o sul
	"range": [-19.5, 21.5, 0.9],
	"bunk": ["alojamento", -22.0, -13.0, 1.04],
	"ward": [-10.0, -22.0, 0.43],
	"mess": [-24.5, 6.5, 1.75],
	"canopy": false, ## refeitório só com a lona, sem o pavilhão
	"fire": [-6.0, 6.6, 0.0],
	"tents": [["barraca", 11.0, -22.0, -0.45], ["barraca_domo", 19.5, -20.0, -0.75], ["barraca_pau", -12.0, 23.5, 2.7], ["barraca_remendada", -7.0, 26.0, 2.9]],
	"things": [["torre", -18.7, -22.6], ["torre", 24.5, 15.9], ["caixa_dagua", 25.0, -13.0],
		["caixa", 3.6, -5.6, 0.3], ["caixa", 4.6, -7.1, 0.9], ["caixa", -4.6, -10.8, 0.1],
		["kit_expedicao", 14.6, -19.4, 0.8], ["kit_trilha", -9.6, 22.3, 0.4], ["corda_rolo", 7.8, -4.2, 0.4], ["corda_rolo", -15.4, 0.9, 1.4], ["botijao", -8.5, 9.5, 0.3],
		["toldo", 10.5, 20.0, 0.45], ["toldo", 17.0, 16.0, 0.75], ["utilitario", 17.0, 16.0, 2.3208], ["pneus", 13.2, 20.4, 0.3], ["bau_municao", 14.6, 19.6, 2.4], ["barril", 19.9, 13.0, 0.4], ["barril", 20.6, 13.5, 1.4],
		["gerador", 5.2, -24.2, 0.15], ["torre_luz", -14.2, 14.6, -0.8]],
	"rides": [["quadri_areia", 9.69, 20.4, 0.45], ["moto", 11.22, 19.65, 0.45], ["jipe_militar", 21.6, 9.0, 0.95]],
	"mechanic": [13.6, 17.6, 0.5],
	"patrols": [["m4", [-3.0, 26.0], [-16.0, 13.0], [-10.0, 15.5]], ["m16", [5.0, 25.0], [24.0, 3.0], [8.0, 6.0]], ["m4", [-16.5, -14.0], [-7.0, -13.0], [8.0, -14.0], [-6.0, -1.0]]],
	"planks": [[Vector2(1.5, 13), Vector2(1.2, 2), Vector2(0, -4.4)], [Vector2(1.2, 2), Vector2(8.6, -3.6)], [Vector2(0.4, -2.4), Vector2(-10.2, -2.6)], [Vector2(-1.4, -10.2), Vector2(-0.4, -14.6)],
		[Vector2(-3.4, -8.8), Vector2(-10.5, -10.0), Vector2(-17.6, -10.6)], [Vector2(-9.2, -10.0), Vector2(-8.4, -17.6)], [Vector2(-10.6, -1.0), Vector2(-14.8, 5.0), Vector2(-20.0, 5.6)]], ## passarelas
	"lights": [[2.6, 7.0], [5.2, 0.4], [-5.0, -1.4], [-7.2, -8.4], [-15.0, -9.4], [-13.6, 5.6], [3.0, -13.6]], ## lampiões nos postes
}
