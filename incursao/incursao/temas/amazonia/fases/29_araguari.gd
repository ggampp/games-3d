extends RefCounted

const FASE := {
	"id": "araguari", "after": "moita", "escape": true, "base": "ararajuba", "mata": "escudo", "name": "Barranco do Araguari", "place": "Rio Araguari, Amapá", "at": Vector2(-51.95, 0.70), "tag": -1,
	"tents": ["toldo", "barraca_remendada", "barraca_pau", "toldo"],
	"gear": [["barril", -13.5, 13.0, 0.3], ["botijao", 15.8, -4.4, 1.2], ["cama_velha", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "combustivel", "tanks": "conteiner", "convoy": [], "clima": "chuva", "when": "Tempo de chuva", "level": 3, "foes": 21, "seed": 4759,
	"lay": {"flip": -1.0, "start": -11.0, "river": -8.0, "camp": 4.0}, "mix": {"palmeira": 1.3},
	"say": {"combustivel": {"task": "Destrua o diesel do barranco: %s", "hint": "O diesel está em três depósitos, no alto do barranco.", "done": "Os três depósitos queimaram! Sigam para a extração.", "won": "depois de queimar o diesel do barranco."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Amapari", 0.884, 0.399, 35.6]]},
	"task": "Queimar o diesel do barranco",
	"brief": "O rio sobe rápido neste barranco, e por isso o diesel fica no alto, em três depósitos na terra firme. Sem ele as bombas param. Queimem os três. A descida é de corda. Não há estrada.",
}
