extends RefCounted
## Traçado de encosta: a equipe chega pelo sudeste, cruza o rio pela ponte do oeste e acha o
## acampamento no canto noroeste; a extração fica do outro lado, a leste.
## As coordenadas e as chaves são as de ribeira.gd.

const TRACADO := {
	"start": Vector2(34, 98), "camp": Vector2(-28, -58), "extraction": Vector2(44, -76),
	"bridge": -20.0, "rope": 40.0,
	"camp_id": "comando", "turn": 0.0,
	"trails": [
		[Vector2(34, 108), Vector2(34, 90), Vector2(22, 74), Vector2(28, 56), Vector2(8, 40), Vector2(-12, 28), Vector2(-20, 20), Vector2(-20, 0), Vector2(-14, -14), Vector2(-22, -30), Vector2(-28, -58)],
		[Vector2(28, 56), Vector2(42, 42), Vector2(42, 28), Vector2(40, 14), Vector2(40, 4), Vector2(36, -12), Vector2(18, -30), Vector2(0, -48), Vector2(-14, -56)],
		[Vector2(-16, -64), Vector2(4, -74), Vector2(26, -78), Vector2(44, -76)],
	],
	"far": {"extraction": Vector2(-44, 76), "trail": [Vector2(-12, 28), Vector2(-26, 42), Vector2(-40, 56), Vector2(-44, 76)]},
	"rides": [], "parked": [],
	"cargoes": [Vector2(36.5, 53.5), Vector2(31.5, -22.5), Vector2(-18.5, -73.5)],
	"ammo": [Vector2(30.5, 88)],
	"sandbags": [[-24.4, -1.0, 0.0], [-15.6, -1.0, 0.0]],
	"routes": [
		[Vector2(27, 68), Vector2(27, 58)],
		[Vector2(42, 45), Vector2(42, 30), Vector2(32, 55)],
		[Vector2(10, 41), Vector2(-2, 34), Vector2(18, 50)],
		[Vector2(-21.5, -3)],
		[Vector2(-18.5, -3), Vector2(-20, 12)],
		[Vector2(36, -14), Vector2(22, -26)],
	],
	"extra": [
		[Vector2(-4, -68), Vector2(8, -75)], [Vector2(36, 48), Vector2(28, 58)], [Vector2(-18, -24), Vector2(-14, -16)], [Vector2(18, 49), Vector2(8, 40)],
		[Vector2(30, -78), Vector2(41, -75)], [Vector2(-36, -37), Vector2(-22, -33)], [Vector2(-9, -56), Vector2(-9, -66)], [Vector2(40, 0), Vector2(36, -13)],
		[Vector2(-23, -73), Vector2(-33, -74)], [Vector2(42, 24), Vector2(42, 36)], [Vector2(6, -42), Vector2(12, -36)], [Vector2(-12, 28), Vector2(-19, 21)],
		[Vector2(-33, -49), Vector2(-24, -48)], [Vector2(14, -76), Vector2(27, -78)], [Vector2(-16, -8), Vector2(-14, -18)], [Vector2(24, -24), Vector2(10, -38)],
		[Vector2(-41, -52), Vector2(-41, -62)], [Vector2(-3, -51), Vector2(-9, -54)], [Vector2(-38, -76), Vector2(-46, -70)], [Vector2(-50, -58), Vector2(-48, -48)],
		[Vector2(23, 74), Vector2(30, 82)],
	],
	"thin": [12, 5, 11, 3, 1],
	"elite": {3: 1, 6: 0, 8: 1},
	"defense": [1, 3, 7, 9, 11, 14, 20, 13],
	"hiding": [
		Vector2(6, 45), Vector2(-14, 22), Vector2(-26, 21), Vector2(-9, -18), Vector2(-27, -24),
		Vector2(-46, -44), Vector2(-52, -66), Vector2(-4, -58), Vector2(-20, -81), Vector2(-36, -81),
		Vector2(32, -8), Vector2(22, 62), Vector2(36, 68), Vector2(20, 82),
	],
	"backup": [Vector2(58, -96), Vector2(44, -50), Vector2(-58, -22), Vector2(6, -98)],
	"gates": [Vector2(22, -64), Vector2(-58, -24), Vector2(-14, -98), Vector2(20, -28), Vector2(-14, -12)],
}
