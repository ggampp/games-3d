extends RefCounted

const FASE := {
	"id": "galeria_rr", "after": "anaua", "base": "jacamim", "mata": "galeria", "name": "Mata de Galeria", "place": "Ao sul de Boa Vista, Roraima", "at": Vector2(-61.40, 2.55), "tag": -1,
	"tents": ["toldo", "barraca_remendada", "toldo", "barraca_pau"],
	"gear": [["barril", -13.5, 13.0, 0.3], ["botijao", 15.8, -4.4, 1.2], ["cama_velha", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "combustivel", "convoy": [], "clima": "sol", "when": "Verão, sol forte", "level": 2, "foes": 17, "seed": 3779,
	"lay": {"flip": -1.0, "start": 6.0, "river": 4.0, "camp": -5.0}, "mix": {"palmeira": 1.2},
	"say": {"combustivel": {"task": "Destrua o diesel da galeria: %s", "hint": "O diesel está em três depósitos na beira do lavrado.", "done": "Os três depósitos queimaram! Sigam para a extração.", "won": "depois de queimar o diesel da galeria."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Morros", 0.333, 0.949, 0.0]]},
	"task": "Queimar o diesel escondido na galeria",
	"brief": "Uma faixa de mata acompanha o igarapé no meio do lavrado. Ali fica o diesel da próxima temporada do garimpo, em três depósitos. Queimem os três. Do lado de fora é campo aberto: ninguém foge sem ser visto. A descida é de corda. Não há estrada.",
}
