extends RefCounted

const FASE := {
	"id": "pindare", "after": "babacu", "base": "babacu", "acampamento": "carvoaria", "mata": "cocais", "name": "O Pindaré", "place": "Rio Pindaré, Maranhão", "at": Vector2(-45.55, -3.45), "tag": -1,
	"goal": "combustivel", "tanks": "conteiner", "convoy": [], "clima": "chuva", "when": "Primeira chuva, rio baixo", "level": 2, "foes": 17, "seed": 5441,
	"lay": {"flip": -1.0, "start": 9.0, "river": 6.0, "camp": -3.0}, "mix": {"embauba": 1.3},
	"say": {"combustivel": {"task": "Destrua o diesel da margem: %s", "hint": "O diesel está em três depósitos na margem.", "done": "Os três depósitos queimaram! Sigam para a extração.", "won": "depois de queimar o diesel da margem."}},
	"region": {"km": 16.0, "x": 0.4, "names": []},
	"task": "Queimar o diesel deixado na margem",
	"brief": "Com o rio baixo a balsa não subiu, e o diesel dos tratores da carvoaria ficou em três depósitos na margem. Queimem os três antes que o rio encha. A descida é de corda. Não há estrada.",
}
