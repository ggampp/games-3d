extends RefCounted
## Acampamento com tenda de comando, quatro barracas em volta da fogueira e antena de rádio.
## Tudo em relação ao centro dele: x para leste, z para o sul; o último número é o giro.
## O traçado diz onde ele fica e a fase escolhe as barracas (`tents`) e os objetos (`gear`).

const ACAMPAMENTO := {
	"casa": "na tenda de comando", # onde estão os dados ou o refém: entra nos textos no lugar de {casa}
	"data": Vector2(-3, -9), # onde estão os dados, o refém ou o primeiro lote
	"command": Vector2(-3, -9.5), "radio": Vector2(-3, -11), "mast": Vector2(3.5, -13), "fire": Vector2(0, 3),
	"tents": [[-14, -5, 0.5], [-15, 5, 1.2], [13, -9, -0.6], [15, 1, -1.4]],
	"crates": [[6, 5, 0.2], [7.2, 4, 0.5], [-8, 2, 0.9], [9, -5, 0.1], [-10, 11, 0.3], [4, 11, 0.7], [-5, -3, 0.4]],
	"stacked": [6.4, 4.6, 0.8], # caixa em cima das outras
	"sandbags": [[-6, 18, 0.1], [6, 18, -0.1], [-19, 11, 0.9], [19, 9, -0.9], [18, -9, 0.5]],
	## Só na defesa de um posto amigo: barricadas a mais, onde ficam os soldados e o mastro da bandeira.
	"more_bags": [[-8.5, -18.5, 0.1], [8.5, -18.5, -0.1], [-19.5, -6, 1.57]],
	"posts": [[-6, 16.6], [6, 16.6], [-17.4, 10.2], [17.3, 8.0], [16.4, -6.9], [-8.5, -17.1], [8.5, -17.1], [-17.8, -7.6]],
	"flag": Vector2(5.2, -5.8),
	"ammo": [Vector2(9.5, -2), Vector2(-10.5, -1)],
	"depots": [Vector2(11, 10.5), Vector2(-10.5, -10), Vector2(9.5, -15.5)], # combustível
	"samples": [[11, 10.5, 0.5], [-10.5, -10.5, 1.9]], # amostras, além da que está em `data`
	## Guardas, na ordem em que entram depois das rondas do traçado.
	"guards": [
		[Vector2(-3, 16), Vector2(6, 14), Vector2(-9, 9)],
		[Vector2(2.5, 4)],
		[Vector2(-2, 5)],
		[Vector2(-4.6, -5.2)],
		[Vector2(10, 0), Vector2(16, 9), Vector2(10, -12)],
		[Vector2(-11, -1), Vector2(-18, 7), Vector2(-10, -13)],
		[Vector2(5, -16), Vector2(-7, -16)],
	],
	"sidearms": [1, 2, 3, 6], # quais deles levam só pistola
	"boss": 3, "boss_walk": [Vector2(1.0, -2.5), Vector2(-7.0, -1.0)],
	"elite": {0: 0, 3: 1, 4: 1, 5: 0}, # quais são tropa de elite nas fases de nível 3 em diante, e de qual das duas
}
