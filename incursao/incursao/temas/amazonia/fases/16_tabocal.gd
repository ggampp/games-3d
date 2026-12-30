extends RefCounted

const FASE := {
	"id": "tabocal", "after": "anaua", "base": "envira", "acampamento": "serraria", "mata": "tabocal", "name": "O Tabocal", "place": "Alto Rio Gregório, Acre", "at": Vector2(-71.15, -8.75),
	"goal": "dados", "convoy": [], "clima": "chuva", "when": "Tempo de chuva", "level": 1, "foes": 14, "seed": 2591,
	"lay": {"flip": -1.0, "start": 6.0, "river": -5.0, "camp": 3.0}, "mix": {"bambu": 1.6},
	"say": {"dados": {"task": "Copie o caderno {casa}", "label": "Copiar o caderno", "done": "Caderno copiado! Sigam para a extração.", "hint": "O caderno de quem tira a madeira está {casa}.", "won": "com o caderno do tabocal."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Muru", 0.809, 0.631, 6.3], ["Igarapé Colombo", 0.932, 0.719, 57.1]]},
	"task": "Copiar o caderno de quem tira a madeira",
	"brief": "No tabocal a vista fecha antes dos dezessete metros, e o bambu tem espinho. Quem derruba a mata aqui anota tudo num caderno, guardado no barraco de tábua. Copiem o caderno. A chuva abafa os passos dos dois lados. A descida é de corda. Não há estrada.",
}
