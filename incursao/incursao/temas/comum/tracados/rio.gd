extends RefCounted
## Traçado de rio navegável: 900 m de canal largo ao sul de ribeira.gd, que entra pelo sul do mapa, dá voltas entre a mata
## e sai pelo oeste. No norte há um trapiche, no começo do rastro do acampamento; no sul, outro, com a clareira ao lado.
## A fase diz em `barco` como o usa: "ida" (a equipe chega de barco), "fuga" (foge nele) ou "ida_volta".
## `rio.line` é o meio do canal, do sul para o norte; `half`, a meia largura. `ports`: [ponto em terra perto da beira, clareira].
## `things`: [modelo, quanto do curso (0 a 1), de que lado do meio (-1 oeste a 1 leste, em meias larguras), giro].

const TRACADO := {
	"base": "ribeira",
	"area": Rect2(-100, -110, 200, 1060),
	"swell": 8.0, "rough": 1.3,
	"rides": [], "parked": [],
	"trails": [
		[Vector2(0, 131), Vector2(1, 118), Vector2(0, 108), Vector2(0, 90), Vector2(8, 72), Vector2(-4, 54), Vector2(6, 36), Vector2(14, 20), Vector2(14, 0), Vector2(8, -14), Vector2(0, -26), Vector2(0, -45)],
		[Vector2(-4, 54), Vector2(-26, 42), Vector2(-44, 28), Vector2(-48, 14), Vector2(-48, 4), Vector2(-42, -14), Vector2(-30, -34), Vector2(-18, -45)],
		[Vector2(12, -50), Vector2(28, -62), Vector2(40, -78), Vector2(48, -92)],
	],
	"far": {"extraction": Vector2(-6, 850), "trail": [Vector2(15, 845), Vector2(6, 848), Vector2(-6, 850)]},
	"rio": {
		"half": 20.0,
		"line": [Vector2(-14, 985), Vector2(8, 930), Vector2(36, 872), Vector2(48, 806), Vector2(34, 742), Vector2(2, 694), Vector2(-30, 646), Vector2(-48, 584), Vector2(-44, 520), Vector2(-18, 466),
			Vector2(16, 420), Vector2(44, 368), Vector2(52, 306), Vector2(44, 246), Vector2(24, 194), Vector2(-4, 160), Vector2(-44, 148), Vector2(-86, 150), Vector2(-132, 162)],
		"ports": {"norte": [Vector2(0, 131), Vector2(0, 108)], "sul": [Vector2(15, 845), Vector2(-6, 850)]},
		"things": [["tronqueira", 0.27, 0.55, 0.8], ["canoa", 0.335, -0.70, 0.3], ["tronqueira", 0.42, -0.50, -0.9], ["pesqueiro", 0.50, 0.62, 0.15], ["tronqueira", 0.60, 0.45, 2.2], ["canoa", 0.665, 0.72, -0.2], ["tronqueira", 0.735, -0.55, 0.6]],
	},
}
