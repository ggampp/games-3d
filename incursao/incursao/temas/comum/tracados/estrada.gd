extends RefCounted
## Traçado comprido: o helicóptero deixa a equipe em uma clareira 800 m ao sul e há 1 km de estrada
## de terra, entre morros, até o começo do rastro. Dali em diante é o traçado de ribeira.gd.
## `base` diz sobre qual traçado este é feito: só o que muda está aqui.
## `area` é onde se anda (x, z, largura, comprimento, em metros). O comprimento mais 40 tem de ser
## múltiplo de 20, e a largura mais 40, de 30: é o tamanho dos blocos do chão.
## `roads` são trilhas para veículos: sem árvores, com sulcos e buracos; as curvas são sorteadas em volta destes pontos (road.gd). `swell` é a altura dos
## morros que a estrada cruza, e `rough` multiplica os morros pequenos da mata em volta.

const TRACADO := {
	"base": "ribeira",
	"area": Rect2(-100, -110, 200, 1060),
	"start": Vector2(30, 900),
	"far": {"extraction": Vector2(-8.4, 470.8), "trail": [Vector2(2, 460), Vector2(-8.4, 470.8)]}, # na beira da estrada, a uns 500 m do acampamento
	"swell": 11.0, "rough": 1.5,
	"rides": ["quadri", "moto", "jipe_militar"], # o que o grupo de apoio deixou para a equipe na clareira da chegada
	"parked": [["moto_velha", 24.0, -55.6, -0.93], ["moto_carga", 26.6, -57.6, -0.93]], # veículos do inimigo: modelo, x, z, rumo
	"roads": [
		[Vector2(30, 912), Vector2(30, 880), Vector2(22, 850), Vector2(2, 820), Vector2(-24, 795), Vector2(-44, 765), Vector2(-52, 730), Vector2(-46, 695), Vector2(-28, 665),
			Vector2(-2, 640), Vector2(24, 615), Vector2(44, 585), Vector2(52, 550), Vector2(46, 515), Vector2(28, 485), Vector2(2, 460), Vector2(-24, 435), Vector2(-44, 405),
			Vector2(-52, 370), Vector2(-46, 335), Vector2(-28, 305), Vector2(-4, 280), Vector2(18, 255), Vector2(34, 225), Vector2(38, 195), Vector2(30, 165), Vector2(14, 140),
			Vector2(2, 122), Vector2(0, 106)],
	],
}
