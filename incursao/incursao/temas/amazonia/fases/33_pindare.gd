extends RefCounted

const FASE := {
	"id": "pindare", "after": "babacu", "base": "babacu", "mata": "cocais", "name": "O Pindaré", "place": "Rio Pindaré, Maranhão", "at": Vector2(-45.55, -3.45), "tag": -1,
	"tents": ["toldo", "barraca_pau", "barraca_remendada", "toldo"],
	"gear": [["barril", -13.5, 13.0, 0.3], ["botijao", 15.8, -4.4, 1.2], ["cama_velha", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "combustivel", "tanks": "conteiner", "convoy": [], "clima": "chuva", "when": "Primeira chuva, rio baixo", "level": 2, "foes": 17, "seed": 5441,
	"lay": {"flip": -1.0, "start": 9.0, "river": 6.0, "camp": -3.0}, "mix": {"embauba": 1.3},
	"say": {"combustivel": {"task": "Destrua o diesel da margem: %s", "hint": "O diesel está em três depósitos na margem.", "done": "Os três depósitos queimaram! Sigam para a extração.", "won": "depois de queimar o diesel da margem."}},
	"region": {"km": 16.0, "x": 0.4, "names": []},
	"task": "Queimar o diesel deixado na margem",
	"brief": "Com o rio baixo a balsa não subiu, e o diesel dos tratores ficou em três depósitos na margem. Queimem os três antes que o rio encha. A descida é de corda. Não há estrada.",
}
