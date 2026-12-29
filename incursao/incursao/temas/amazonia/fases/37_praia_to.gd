extends RefCounted

const FASE := {
	"id": "praia_to", "after": "bico", "base": "curio", "mata": "praia", "water": "clara", "name": "Praia do Tocantins", "place": "Rio Tocantins, norte do estado", "at": Vector2(-47.50, -7.45), "tag": -1,
	"tents": ["toldo", "barraca_remendada", "toldo", "barraca_pau"],
	"gear": [["carga", -13.5, 13.0, 0.3], ["corda_rolo", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "cargas", "convoy": [], "clima": "sol", "when": "Verão, sol forte", "level": 3, "foes": 20, "seed": 6143,
	"lay": {"flip": -1.0, "start": -9.0, "river": -6.0, "camp": -4.0}, "mix": {"embauba": 1.3},
	"say": {"cargas": {"task": "Marque os fardos da praia: %s", "hint": "Os fardos estão entre a areia e a mata.", "done": "Tudo marcado! Sigam para a extração.", "won": "com os fardos da praia marcados."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Itapicuru", 0.849, 0.683, -0.2]]},
	"task": "Marcar três fardos na praia",
	"brief": "No verão o Tocantins abre praia. A carga chega de barco e some na mata antes do amanhecer. Há três fardos entre a areia e as árvores. Ponham um rastreador em cada um. A descida é de corda. Não há estrada.",
}
