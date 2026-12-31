extends RefCounted
## Rio navegável sobre o traçado de encosta.gd, com outras curvas e a saída pelo leste. As chaves estão em rio.gd.

const TRACADO := {
	"base": "encosta",
	"area": Rect2(-100, -110, 200, 1060),
	"swell": 9.0, "rough": 1.4,
	"rides": [], "parked": [],
	"trails": [
		[Vector2(32, 137), Vector2(35, 122), Vector2(34, 108), Vector2(34, 90), Vector2(22, 74), Vector2(28, 56), Vector2(8, 40), Vector2(-12, 28), Vector2(-20, 20), Vector2(-20, 0), Vector2(-14, -14), Vector2(-22, -30), Vector2(-28, -58)],
		[Vector2(28, 56), Vector2(42, 42), Vector2(42, 28), Vector2(40, 14), Vector2(40, 4), Vector2(36, -12), Vector2(18, -30), Vector2(0, -48), Vector2(-14, -56)],
		[Vector2(-16, -64), Vector2(4, -74), Vector2(26, -78), Vector2(44, -76)],
	],
	"far": {"extraction": Vector2(4, 846), "trail": [Vector2(-17, 841), Vector2(-8, 843), Vector2(4, 846)]},
	"rio": {
		"half": 19.0,
		"line": [Vector2(12, 985), Vector2(-14, 930), Vector2(-40, 870), Vector2(-50, 804), Vector2(-34, 742), Vector2(-4, 692), Vector2(28, 640), Vector2(46, 580), Vector2(42, 516), Vector2(16, 462),
			Vector2(-16, 414), Vector2(-42, 364), Vector2(-52, 304), Vector2(-44, 246), Vector2(-14, 196), Vector2(26, 168), Vector2(72, 156), Vector2(132, 160)],
		"ports": {"norte": [Vector2(32, 137), Vector2(34, 108)], "sul": [Vector2(-17, 841), Vector2(4, 846)]},
		"things": [["tronqueira", 0.26, -0.50, 0.7], ["pesqueiro", 0.345, 0.62, 0.1], ["tronqueira", 0.44, 0.50, -0.8], ["canoa", 0.50, -0.72, 0.4], ["tronqueira", 0.585, -0.48, 2.0], ["canoa", 0.64, 0.70, -0.3], ["tronqueira", 0.72, 0.52, 0.9]],
	},
}
