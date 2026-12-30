extends RefCounted

const FASE := {
	"id": "caroebe", "after": "galeria_rr", "escape": true, "base": "jacamim", "acampamento": "laboratorio", "mata": "terra_firme", "water": "clara", "name": "Noite no Caroebe", "place": "Sudeste de Roraima", "at": Vector2(-59.85, 0.65),
	"goal": "refem", "convoy": [], "clima": "noite", "when": "Noite fechada", "level": 3, "foes": 21, "seed": 3947,
	"lay": {"flip": 1.0, "start": 9.0, "river": -9.0, "camp": 2.0}, "mix": {"antigo": 1.4},
	"hostage": {"name": "Dora", "look": "sobrevivente"},
	"say": {"refem": {"task": "Solte {nome} {casa}", "hint": "{nome} está {casa}, sob guarda.", "label": "Cortar as cordas", "done": "{nome} está com vocês. Levem até a clareira.", "won": "com {nome} a salvo.", "wait": "O helicóptero só vem com {nome} na clareira.", "lost": "{nome} morreu."}},
	"region": {"km": 16.0, "x": 0.4, "names": []},
	"task": "Tirar Dora do acampamento",
	"brief": "De noite a mata do sudeste fecha, e o ouvido vale mais que o olho. O acampamento é um laboratório de droga. Dora cozinhava para eles, viu o que não devia e está presa no barraco de tábua. Tirem-na de lá. A descida é de corda. Não há estrada.",
}
