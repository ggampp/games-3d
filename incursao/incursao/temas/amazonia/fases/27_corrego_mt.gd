extends RefCounted

const FASE := {
	"id": "corrego_mt", "after": "teles", "base": "anhuma", "mata": "terra_firme", "water": "clara", "name": "O Córrego", "place": "Norte do Mato Grosso", "at": Vector2(-54.15, -10.95),
	"tents": ["tenda_lona", "barraca", "toldo", "barraca_domo"],
	"gear": [["estante_lab", -13.5, 13.0, 0.3], ["caixa_metal", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "amostras", "convoy": [], "clima": "friagem", "when": "Madrugada de friagem", "level": 2, "foes": 17, "seed": 4423,
	"lay": {"flip": -1.0, "start": 11.0, "river": -4.0, "camp": 5.0}, "mix": {"antigo": 1.3},
	"say": {"amostras": {"hint": "Os lotes estão nas caixas do acampamento e em volta dele."}},
	"task": "Recuperar três lotes de amostras roubadas",
	"brief": "A friagem calou os bichos. Na névoa o córrego some entre as raízes. O rastro é recente: galho deitado, folha virada, pegada com a borda viva. Ele leva a um laboratório de campanha. Peguem os três lotes. A descida é de corda. Não há estrada.",
}
