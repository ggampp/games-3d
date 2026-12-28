extends RefCounted
## Traçado original: a equipe desce do sul ao norte, cruza o rio pela ponte e acha o acampamento no
## meio da mata; o helicóptero espera no canto nordeste.
## Coordenadas em metros: x de oeste a leste, z de norte (negativo) a sul. O mapa vai de -64 a 64 em x
## e de -104 a 104 em z, e o rio corre sempre em z = 10. A fase ainda pode espelhar e deslocar (`lay`).

const TRACADO := {
	"start": Vector2(0, 98), "camp": Vector2(0, -45), "extraction": Vector2(48, -92),
	"bridge": 14.0, "rope": -48.0, # onde ficam a ponte e a travessia de corda
	"camp_id": "comando", "turn": 0.0, # qual acampamento e quanto ele gira
	## Rastros quase apagados no mato. Não há árvore neles: é por onde a equipe e os inimigos passam.
	## O primeiro vai da partida ao acampamento, o segundo é o desvio e o terceiro leva à extração.
	"trails": [
		[Vector2(0, 108), Vector2(0, 90), Vector2(8, 72), Vector2(-4, 54), Vector2(6, 36), Vector2(14, 20), Vector2(14, 0), Vector2(8, -14), Vector2(0, -26), Vector2(0, -45)],
		[Vector2(-4, 54), Vector2(-26, 42), Vector2(-44, 28), Vector2(-48, 14), Vector2(-48, 4), Vector2(-42, -14), Vector2(-30, -34), Vector2(-18, -45)],
		[Vector2(12, -50), Vector2(28, -62), Vector2(40, -78), Vector2(48, -92)],
	],
	## Nas fases com `escape`, a extração é esta, do outro lado do rio, e este é o rastro que leva a ela; o de cima continua lá.
	"far": {"extraction": Vector2(-40, 82), "trail": [Vector2(-44, 28), Vector2(-50, 46), Vector2(-46, 66), Vector2(-40, 82)]},
	"rides": [], "parked": [], # veículos prontos, da equipe e do inimigo: só onde há estrada (ver estrada.gd)
	"cargoes": [Vector2(-27.5, 47.5), Vector2(-40.5, -8.5), Vector2(9.5, -60.5)], # cargas de contrabando
	"ammo": [Vector2(3.5, 88)], # munição fora do acampamento
	"sandbags": [[9.6, -1.0, 0.0], [18.4, -1.0, 0.0]], # barricadas fora do acampamento
	## Rondas na mata, na ordem em que entram; as de `extra` completam o número que a fase e a dificuldade pedem.
	"routes": [
		[Vector2(5, 68), Vector2(-4, 52)],
		[Vector2(-20, 45), Vector2(-42, 30), Vector2(-30, 55)],
		[Vector2(6, 38), Vector2(12, 26), Vector2(26, 36)],
		[Vector2(12.5, -3)],
		[Vector2(15.5, -3), Vector2(14, 12)],
		[Vector2(-40, -18), Vector2(-26, -30)],
	],
	"extra": [
		[Vector2(20, -56), Vector2(30, -63)], [Vector2(-28, 43), Vector2(-14, 50)], [Vector2(-16, -29), Vector2(-5, -25)], [Vector2(4, 46), Vector2(-3, 55)],
		[Vector2(38, -75), Vector2(45, -88)], [Vector2(17, -30), Vector2(8, -25)], [Vector2(-20, -52), Vector2(-16, -59)], [Vector2(-45, -4), Vector2(-41, -17)],
		[Vector2(3, -51), Vector2(7, -56)], [Vector2(-46, 24), Vector2(-38, 33)], [Vector2(15, -62), Vector2(7, -66)], [Vector2(9, 32), Vector2(14, 21)],
		[Vector2(-6, -44), Vector2(-11, -36)], [Vector2(31, -65), Vector2(41, -79)], [Vector2(14, -8), Vector2(8, -17)], [Vector2(-32, -27), Vector2(-24, -39)],
		[Vector2(0, -37), Vector2(5, -44)], [Vector2(22, -44), Vector2(21, -51)], [Vector2(-9, -63), Vector2(1, -65)], [Vector2(-23, -45), Vector2(-22, -35)],
		[Vector2(2, 60), Vector2(6, 70)],
	],
	"thin": [12, 5, 11, 3, 1], # quem sai primeiro quando a dificuldade pede menos gente: rondas e depois guardas
	"elite": {3: 1, 6: 0, 8: 1}, # quais de `extra` são tropa de elite
	"defense": [1, 3, 7, 9, 11, 14, 20, 13], # quais de `extra` valem quando o posto está vazio
	"hiding": [
		Vector2(10, 32), Vector2(9, 21), Vector2(20, 21), Vector2(-11, -21), Vector2(10, -22),
		Vector2(-24, -38), Vector2(-22, -52), Vector2(24, -46), Vector2(8, -66), Vector2(-8, -64),
		Vector2(-39, -14), Vector2(3, 50), Vector2(-9, 60), Vector2(13, 78),
	], # moitas em que se pode esconder
	"backup": [Vector2(-58, -92), Vector2(-50, -60), Vector2(56, -40), Vector2(20, -98)], # de onde vêm os reforços
	"gates": [Vector2(-46, -60), Vector2(50, -44), Vector2(16, -98), Vector2(-46, -14), Vector2(12, -8)], # e as ondas
}
