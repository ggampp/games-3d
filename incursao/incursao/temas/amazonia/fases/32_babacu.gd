extends RefCounted

const FASE := {
	"id": "babacu", "after": "igarape_jari", "base": "babacu", "mata": "cocais", "name": "O Babaçu", "place": "Mata dos Cocais, Maranhão", "at": Vector2(-44.70, -4.75),
	"tents": ["toldo", "barraca_remendada", "toldo", "barraca_pau"],
	"gear": [["carga", -13.5, 13.0, 0.3], ["corda_rolo", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "cargas", "convoy": [], "clima": "sol", "when": "Manhã de sol", "level": 1, "foes": 13, "seed": 5273,
	"lay": {"flip": 1.0, "start": -5.0, "river": -5.0, "camp": 2.0}, "mix": {},
	"say": {"cargas": {"task": "Marque os fardos do palmeiral: %s", "hint": "Os fardos estão na sombra das palmeiras.", "done": "Tudo marcado! Sigam para a extração.", "won": "com os fardos do palmeiral marcados."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Morros", 0.106, 0.798, 0.0]]},
	"task": "Marcar três fardos no palmeiral",
	"brief": "No palmeiral a sombra é baixa e o chão é de palha seca: cada passo estala. A carga está em três fardos, à espera do caminhão. Ponham um rastreador em cada um. A descida é de corda. Não há estrada.",
}
