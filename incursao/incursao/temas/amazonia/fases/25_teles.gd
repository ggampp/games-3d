extends RefCounted

const FASE := {
	"id": "teles", "after": "rio_negro", "base": "anhuma", "acampamento": "pista", "mata": "praia", "water": "clara", "name": "Praia do Teles Pires", "place": "Rio Teles Pires, Mato Grosso", "at": Vector2(-55.60, -10.25),
	"goal": "cargas", "convoy": [], "clima": "sol", "when": "Verão, sol forte", "level": 1, "foes": 13, "seed": 4111,
	"lay": {"flip": -1.0, "start": -7.0, "river": 5.0, "camp": -2.0}, "mix": {"embauba": 1.2},
	"say": {"cargas": {"task": "Marque os fardos da praia: %s", "hint": "Os fardos estão entre a areia e a mata.", "done": "Tudo marcado! Sigam para a extração.", "won": "com os fardos da praia marcados."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Teles Pires", 0.125, 0.423, -9.7]]},
	"task": "Marcar três fardos na praia",
	"brief": "No verão o Teles Pires abre areia, e o fundo aparece. A droga desce o rio até aqui e espera o avião, que está escondido na beira da clareira. Há três fardos entre a praia e a mata. Ponham um rastreador em cada um. A descida é de corda. Não há estrada.",
}
