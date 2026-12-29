extends RefCounted

const FASE := {
	"id": "maquina", "after": "corrego_mt", "base": "anhuma", "mata": "garimpo", "water": "garimpo", "name": "Debaixo da Palha", "place": "Norte do Mato Grosso", "at": Vector2(-56.20, -11.45),
	"tents": ["barraca_remendada", "toldo", "barraca_pau", "barraca"],
	"gear": [["toldo", -13.5, 13.0, 0.3], ["suprimentos", 15.8, -4.4, 1.2], ["cama_velha", -17.6, -0.6, 1.5], ["carga", -14.0, 12.6, 0.8]],
	"goal": "escavadeira", "convoy": [], "clima": "tarde", "when": "Fim de tarde", "level": 3, "foes": 21, "seed": 6653,
	"lay": {"flip": 1.0, "start": -5.0, "river": 4.0, "camp": 0.0}, "mix": {"palmeira": 1.6, "embauba": 1.2},
	"treads": [Vector2(4, -20), Vector2(8, -13), Vector2(13, -8), Vector2(21, -11), Vector2(30, -8), Vector2(38, -12), Vector2(43, -20), Vector2(46, -30)], # da trilha à máquina
	"posts": [[Vector2(41, -25), Vector2(49, -22)], [Vector2(51, -36), Vector2(43, -38)], [Vector2(35, -6), Vector2(27, -13)]],
	"region": {"km": 16.0, "x": 0.4, "names": [["Ribeirão Macaco", 0.109, 0.403, -0.5]]},
	"task": "Achar e destruir a escavadeira",
	"brief": "Uma escavadeira abre em um dia o que cem homens abrem em um mês. Quando ouvem o helicóptero, os garimpeiros a enfiam na mata e a cobrem com folha de palmeira: do alto não se vê nada. No chão, sim. Procurem a marca da esteira depois da ponte e sigam até o fim dela. Tirem a palha, armem a carga no motor e saiam de perto. A descida é de corda.",
}
