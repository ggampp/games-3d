extends RefCounted

const FASE := {
	"id": "praia_to", "after": "bico", "base": "curio", "acampamento": "deposito", "mata": "praia", "water": "clara", "name": "Praia do Tocantins", "place": "Rio Tocantins, norte do estado", "at": Vector2(-47.50, -7.45), "tag": -1,
	"goal": "cargas", "barcos": [["voadeira", 4.0, 5.6, 1.3], ["voadeira", 25.0, 5.4, 1.8]], "convoy": [], "clima": "sol", "when": "Verão, sol forte", "level": 3, "foes": 20, "seed": 6143,
	"lay": {"flip": -1.0, "start": -9.0, "river": -6.0, "camp": -4.0}, "mix": {"embauba": 1.3},
	"say": {"cargas": {"task": "Marque os fardos da praia: %s", "hint": "Os fardos estão entre a areia e a mata.", "done": "Tudo marcado! Sigam para a extração.", "won": "com os fardos da praia marcados."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Itapicuru", 0.849, 0.683, -0.2]]},
	"task": "Marcar três fardos na praia",
	"brief": "No verão o Tocantins abre praia. A droga chega de barco e some na mata antes do amanhecer. Há três fardos entre a areia e as árvores. Ponham um rastreador em cada um. A descida é de corda. Não há estrada.",
}
