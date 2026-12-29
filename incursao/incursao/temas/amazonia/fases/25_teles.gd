extends RefCounted

const FASE := {
	"id": "teles", "after": "rio_negro", "base": "anhuma", "mata": "praia", "water": "clara", "name": "Praia do Teles Pires", "place": "Rio Teles Pires, Mato Grosso", "at": Vector2(-55.60, -10.25),
	"tents": ["toldo", "barraca_remendada", "toldo", "barraca_pau"],
	"gear": [["carga", -13.5, 13.0, 0.3], ["corda_rolo", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "cargas", "convoy": [], "clima": "sol", "when": "Verão, sol forte", "level": 1, "foes": 13, "seed": 4111,
	"lay": {"flip": -1.0, "start": -7.0, "river": 5.0, "camp": -2.0}, "mix": {"embauba": 1.2},
	"say": {"cargas": {"task": "Marque os fardos da praia: %s", "hint": "Os fardos estão entre a areia e a mata.", "done": "Tudo marcado! Sigam para a extração.", "won": "com os fardos da praia marcados."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Teles Pires", 0.125, 0.423, -9.7]]},
	"task": "Marcar três fardos na praia",
	"brief": "No verão o Teles Pires abre areia, e o fundo aparece. A carga desce o rio até aqui e espera o avião. Há três fardos entre a praia e a mata. Ponham um rastreador em cada um. A descida é de corda. Não há estrada.",
}
