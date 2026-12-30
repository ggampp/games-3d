extends RefCounted

const FASE := {
	"id": "praia_purus", "after": "caipora", "base": "envira", "acampamento": "cacadores", "mata": "praia", "name": "A Praia do Purus", "place": "Rio Purus, Acre", "at": Vector2(-69.60, -9.10), "tag": -1,
	"goal": ["animais", "refem"], "convoy": [], "clima": "noite", "when": "Verão, noite de lua", "level": 3, "foes": 21, "seed": 2749,
	"lay": {"flip": 1.0, "start": -10.0, "river": 6.0, "camp": -3.0}, "mix": {"palmeira": 1.3},
	"hostage": {"name": "Nilo", "look": "sobrevivente"},
	"say": {"refem": {"task": "Solte {nome} {casa}", "hint": "{nome} está sob guarda {casa}, no fim da praia.", "label": "Cortar as cordas", "done": "{nome} está com vocês. Levem até a clareira.", "won": "com {nome} a salvo.", "wait": "O helicóptero só vem com {nome} na clareira.", "lost": "{nome} morreu."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Purus", 0.446, 0.17, -0.7]]},
	"task": "Soltar os animais e tirar Nilo da praia",
	"brief": "No verão o Purus baixa e abre uma praia. As tartarugas sobem para desovar e um grupo as leva às centenas, junto com tudo o que cai na armadilha. Nilo veio trabalhar por um mês, está há quatro sem receber e não o deixam sair. Abram as três gaiolas e tirem-no de lá. A descida é de corda, na restinga. Não há estrada.",
}
