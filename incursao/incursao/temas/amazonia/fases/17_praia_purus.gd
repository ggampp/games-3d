extends RefCounted

const FASE := {
	"id": "praia_purus", "after": "caipora", "base": "envira", "mata": "praia", "name": "A Praia do Purus", "place": "Rio Purus, Acre", "at": Vector2(-69.60, -9.10), "tag": -1,
	"tents": ["toldo", "barraca_remendada", "toldo", "barraca_pau"],
	"gear": [["carga", -13.5, 13.0, 0.3], ["botijao", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "refem", "convoy": [], "clima": "noite", "when": "Verão, noite de lua", "level": 3, "foes": 21, "seed": 2749,
	"lay": {"flip": 1.0, "start": -10.0, "river": 6.0, "camp": -3.0}, "mix": {"palmeira": 1.3},
	"hostage": {"name": "Nilo", "look": "sobrevivente"},
	"say": {"refem": {"task": "Solte {nome} na tenda de comando", "hint": "{nome} está sob guarda na tenda, no fim da praia.", "label": "Cortar as cordas", "done": "{nome} está com vocês. Levem até a clareira.", "won": "com {nome} a salvo.", "wait": "O helicóptero só vem com {nome} na clareira.", "lost": "{nome} morreu."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Purus", 0.446, 0.17, -0.7]]},
	"task": "Tirar Nilo do acampamento da praia",
	"brief": "No verão o Purus baixa e abre uma praia. A vista vai longe, ao contrário do tabocal. Nilo veio trabalhar por um mês, está há quatro sem receber e não o deixam sair. Tirem-no de lá. A descida é de corda, na restinga. Não há estrada.",
}
