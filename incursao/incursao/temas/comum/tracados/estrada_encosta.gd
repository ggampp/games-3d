extends RefCounted
## Traçado comprido sobre o de encosta.gd: 1 km de estrada de terra desde a clareira da chegada,
## 800 m ao sul, até o começo do rastro. As chaves estão explicadas em estrada.gd.

const TRACADO := {
	"base": "encosta",
	"area": Rect2(-100, -110, 200, 1060),
	"start": Vector2(-30, 900),
	"far": {"extraction": Vector2(8.4, 470.8), "trail": [Vector2(-2, 460), Vector2(8.4, 470.8)]},
	"swell": 12.0, "rough": 1.6,
	"rides": ["quadri", "moto", "jipe_militar"], # o que o grupo de apoio deixou para a equipe na clareira da chegada
	"parked": [["moto_velha", -0.6, -67.2, -1.10], ["moto_carga", 2.4, -68.6, -1.10]], # veículos do inimigo: modelo, x, z, rumo
	"roads": [
		[Vector2(-30, 912), Vector2(-30, 880), Vector2(-22, 850), Vector2(-2, 820), Vector2(24, 795), Vector2(44, 765), Vector2(52, 730), Vector2(46, 695), Vector2(28, 665),
			Vector2(2, 640), Vector2(-24, 615), Vector2(-44, 585), Vector2(-52, 550), Vector2(-46, 515), Vector2(-28, 485), Vector2(-2, 460), Vector2(24, 435), Vector2(44, 405),
			Vector2(52, 370), Vector2(46, 335), Vector2(28, 305), Vector2(8, 280), Vector2(-6, 255), Vector2(-8, 225), Vector2(2, 195), Vector2(16, 165), Vector2(28, 140),
			Vector2(33, 122), Vector2(34, 106)],
	],
}
