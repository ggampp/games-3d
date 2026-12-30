extends RefCounted

const FASE := {
	"id": "ramal_to", "after": "praia_to", "escape": true, "base": "curio", "acampamento": "carvoaria", "mata": "galeria", "water": "branca", "name": "O Ramal do Bico", "place": "Norte do Tocantins", "at": Vector2(-48.40, -6.55),
	"tracado": "estrada", "goal": "refem", "rides": ["quadri_areia", "moto", "jipe_militar"], "clima": "noite", "when": "Noite de lua", "level": 4, "foes": 25, "seed": 6481,
	"lay": {"flip": -1.0, "start": 5.0, "river": -7.0, "camp": 4.0}, "mix": {"embauba": 1.4},
	"hostage": {"name": "Luzia", "look": "sobrevivente"},
	"say": {"refem": {"task": "Solte {nome} {casa}", "hint": "{nome} está {casa}, sob guarda.", "label": "Cortar as cordas", "done": "{nome} está com vocês. Levem até a clareira.", "won": "com {nome} a salvo.", "wait": "O helicóptero só vem com {nome} na clareira.", "lost": "{nome} morreu."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Ribeirão Xambioázinho", 0.147, 0.258, 5.4], ["Morros", 0.216, 0.051, 0.0]]},
	"task": "Tirar Luzia do acampamento",
	"brief": "De noite o ramal acaba numa clareira. Luzia denunciou o trabalho sem salário e foi levada para o acampamento. Tirem-na de lá. A descida é a 1 km, onde o apoio deixou jipe e motos: apaguem o motor longe, porque de noite o som corre.",
}
