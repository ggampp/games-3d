extends RefCounted

const FASE := {
	"id": "galeria_to", "after": "teles", "base": "curio", "mata": "galeria", "name": "A Galeria", "place": "Oeste do Tocantins", "at": Vector2(-48.85, -7.85),
	"tents": ["tenda_lona", "barraca", "toldo", "barraca_domo"],
	"gear": [["estante_lab", -13.5, 13.0, 0.3], ["caixa_metal", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "amostras", "convoy": [], "clima": "neblina", "when": "Madrugada com neblina", "level": 1, "foes": 13, "seed": 6311,
	"lay": {"flip": 1.0, "start": 10.0, "river": 5.0, "camp": -5.0}, "mix": {"palmeira": 1.2},
	"say": {"amostras": {"hint": "Os lotes estão nas caixas do acampamento e em volta dele."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio das Cunhãs", 0.209, 0.772, 0.8], ["Ribeirão das Cunhãzinhas", 0.161, 0.42, 0.1], ["Córrego Rico", 0.333, 0.342, 20.0], ["Córrego dos Macacos", 0.491, 0.874, -10.3]]},
	"task": "Recuperar três lotes de amostras roubadas",
	"brief": "A mata é uma faixa estreita ao longo do córrego, e fora dela começa o cerrado. Na névoa a galeria esconde um laboratório de campanha. Peguem os três lotes de amostras. A descida é de corda. Não há estrada.",
}
