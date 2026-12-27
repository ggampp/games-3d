extends RefCounted

const FASE := {
	"id": "serra_neve", "name": "Neve no Cânion", "place": "Cambará do Sul, Rio Grande do Sul", "at": Vector2(-50.12, -29.12), "tag": -1,
	"tracado": "encosta",
	"tents": ["tenda_lona", "barraca", "barraca_domo", "barraca"], "gear": [["cama_velha", -13.0, 12.6, 0.4], ["cama_rustica", 16.4, -4.4, 1.2], ["kit_trilha", 1.9, 3.8, 0.4], ["bau_municao", -8.2, -6.4, 2.2]],
	"goal": "refem", "convoy": ["quadri_areia", "quadri_areia"], "clima": "neve", "when": "Tarde de neve", "level": 3, "foes": 21, "seed": 857,
	"lay": {"flip": -1.0, "start": 0.0, "river": 0.0, "camp": 0.0}, "mix": {"pinheiro": 1.3, "vermelha": 0.4},
	"task": "Libertar o guarda-parque e levá-lo até a extração",
	"brief": "O guarda-parque Nilo Bauer flagrou os madeireiros e não voltou. Está preso na tenda de comando, e a neve não espera. Tragam-no vivo até a clareira.",
	"say": {"refem": {"task": "Liberte o guarda-parque na tenda de comando", "hint": "O guarda-parque está amarrado na tenda de comando.", "label": "Cortar as cordas do guarda-parque",
		"won": "com o guarda-parque vivo.", "wait": "O helicóptero só vem com o guarda-parque na clareira.", "lost": "O guarda-parque morreu."}},
}
