extends RefCounted

const FASE := {
	"id": "tabocal", "after": "anaua", "base": "envira", "mata": "tabocal", "name": "O Tabocal", "place": "Alto Rio Gregório, Acre", "at": Vector2(-71.15, -8.75),
	"tents": ["barraca_pau", "toldo", "barraca_remendada", "barraca_pau"],
	"gear": [["caixa_metal", -13.5, 13.0, 0.3], ["mesa_radio", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "dados", "convoy": [], "clima": "chuva", "when": "Tempo de chuva", "level": 1, "foes": 14, "seed": 2591,
	"lay": {"flip": -1.0, "start": 6.0, "river": -5.0, "camp": 3.0}, "mix": {"bambu": 1.6},
	"say": {"dados": {"task": "Copie o caderno na tenda de comando", "label": "Copiar o caderno", "done": "Caderno copiado! Sigam para a extração.", "hint": "O caderno de quem tira a madeira está na tenda.", "won": "com o caderno do tabocal."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Muru", 0.809, 0.631, 6.3], ["Igarapé Colombo", 0.932, 0.719, 57.1]]},
	"task": "Copiar o caderno de quem tira a madeira",
	"brief": "No tabocal a vista fecha antes dos dezessete metros, e o bambu tem espinho. Quem derruba a mata aqui anota tudo num caderno, guardado na tenda. Copiem o caderno. A chuva abafa os passos dos dois lados. A descida é de corda. Não há estrada.",
}
