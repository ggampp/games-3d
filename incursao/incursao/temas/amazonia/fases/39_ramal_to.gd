extends RefCounted

const FASE := {
	"id": "ramal_to", "after": "praia_to", "escape": true, "base": "curio", "mata": "galeria", "water": "branca", "name": "O Ramal do Bico", "place": "Norte do Tocantins", "at": Vector2(-48.40, -6.55),
	"tents": ["barraca", "barraca_remendada", "tenda_lona", "barraca"],
	"gear": [["mesa_radio", -13.5, 13.0, 0.3], ["lampiao", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["caixa_reforcada", -14.0, 12.6, 0.8]],
	"tracado": "estrada", "goal": "refem", "rides": ["quadri_areia", "moto", "jipe_militar"], "clima": "noite", "when": "Noite de lua", "level": 4, "foes": 25, "seed": 6481,
	"lay": {"flip": -1.0, "start": 5.0, "river": -7.0, "camp": 4.0}, "mix": {"embauba": 1.4},
	"hostage": {"name": "Luzia", "look": "sobrevivente"},
	"say": {"refem": {"task": "Solte {nome} na tenda de comando", "hint": "{nome} está na tenda de comando, sob guarda.", "label": "Cortar as cordas", "done": "{nome} está com vocês. Levem até a clareira.", "won": "com {nome} a salvo.", "wait": "O helicóptero só vem com {nome} na clareira.", "lost": "{nome} morreu."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Ribeirão Xambioázinho", 0.147, 0.258, 5.4], ["Morros", 0.216, 0.051, 0.0]]},
	"task": "Tirar Luzia do acampamento",
	"brief": "De noite o ramal acaba numa clareira. Luzia denunciou o trabalho sem salário e foi levada para o acampamento. Tirem-na de lá. A descida é a 1 km, onde o apoio deixou jipe e motos: apaguem o motor longe, porque de noite o som corre.",
}
