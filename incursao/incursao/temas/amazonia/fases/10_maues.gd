extends RefCounted

const FASE := {
	"id": "maues", "after": "javari", "escape": true, "base": "harpia", "acampamento": "garimpo_poco", "mata": "garimpo", "name": "O Caderno de Maués", "place": "Maués, sul do Amazonas", "at": Vector2(-57.72, -3.38), "tag": -1,
	"goal": ["dados", "refem"], "convoy": [], "clima": "sol", "when": "Manhã, rio amarelo", "level": 3, "foes": 21, "seed": 1601,
	"lay": {"flip": 1.0, "start": -8.0, "river": 5.0, "camp": 2.0}, "mix": {"embauba": 2.2, "palmeira": 1.5, "antigo": 0.35, "bambu": 0.5},
	"hostage": {"name": "Elias", "look": "sobrevivente"},
	"say": {
		"dados": {"task": "Copie o livro da cantina", "hint": "O livro da dívida está {casa} da cantina.", "label": "Copiar o livro da cantina",
			"done": "Livro copiado", "won": "com o livro da cantina."},
		"refem": {"task": "Solte {nome} {casa}", "hint": "{nome} está amarrado {casa}. Ele tentou ir embora.", "label": "Cortar as cordas",
			"done": "{nome} está com vocês. Levem-no vivo até a clareira.", "won": "com {nome} vivo.",
			"wait": "O helicóptero só vem com {nome} na clareira.", "lost": "{nome} morreu."},
	},
	"region": {"km": 16.0, "x": 0.4, "names": [["Paraná do Urariá", 0.18, 0.293, -6.3], ["Rio Maués Açu", 0.338, 0.734, -67.8]]},
	"task": "Copiar o livro da cantina e tirar Elias de lá",
	"brief": "Neste garimpo de poço a estrada não chega. A cantina anota tudo em gramas de ouro, num caderno, e a água do rio é a mesma amarela com que lavam o cascalho. Copiem o livro. Elias tentou sair e está amarrado no barraco de tábua: tragam-no vivo até a clareira. A descida é de corda, no meio da mata.",
}
