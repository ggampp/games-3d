extends RefCounted

const FASE := {
	"id": "contracorrente", "after": "jamari", "escape": true, "base": "mutum", "tracado": "rio_encosta", "barco": "ida_volta", "lancha": "patrulha", "acampamento": "posto_radio", "mata": "varzea", "water": "branca", "name": "Contracorrente", "place": "Rio Mamoré, Rondônia", "at": Vector2(-65.37, -10.43),
	"goal": "refem", "convoy": [], "clima": "sol", "when": "Começo da tarde", "level": 3, "foes": 19, "seed": 8317,
	"patrulhas": [[0.36, 0.66]],
	"lay": {"flip": 1.0, "start": -3.0, "river": 4.0, "camp": 3.0}, "mix": {"embauba": 1.4},
	"hostage": {"name": "Osmar", "look": "colono"},
	"say": {"refem": {"task": "Liberte o barqueiro {casa}", "hint": "O barqueiro está amarrado {casa}.", "label": "Cortar as cordas do barqueiro", "wait": "O helicóptero só vem com o barqueiro na clareira.", "lost": "O barqueiro morreu.", "won": "com o barqueiro vivo."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Mamoré", 0.097, 0.893, 0.4], ["Rio Beni", 0.085, 0.247, -22.1], ["Nova Mamoré", 0.664, 0.259, 0.0]]},
	"task": "Resgatar o barqueiro e voltar pelo rio",
	"brief": "Osmar viu por onde a droga desce e foi levado para o posto de rádio deles. Só se chega pela água. Subam o Mamoré de lancha, passem pela patrulha, encostem no trapiche e soltem o barqueiro. A volta é pelo mesmo rio, e eles já vão saber: o helicóptero espera na clareira do porto de onde vocês saíram."
}
