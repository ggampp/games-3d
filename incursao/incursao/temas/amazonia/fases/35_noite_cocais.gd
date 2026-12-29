extends RefCounted

const FASE := {
	"id": "noite_cocais", "after": "pindare", "escape": true, "base": "babacu", "mata": "cocais", "name": "Noite nos Cocais", "place": "Centro do Maranhão", "at": Vector2(-44.80, -6.20),
	"tents": ["barraca_pau", "barraca_remendada", "toldo", "barraca_pau"],
	"gear": [["caixa_metal", -13.5, 13.0, 0.3], ["lampiao", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "dados", "convoy": [], "clima": "noite", "when": "Noite de lua", "level": 2, "foes": 18, "seed": 5801,
	"lay": {"flip": -1.0, "start": 8.0, "river": -6.0, "camp": -2.0}, "mix": {"palmeira": 1.2},
	"say": {"dados": {"task": "Copie o caderno na tenda de comando", "label": "Copiar o caderno", "done": "Caderno copiado! Sigam para a extração.", "hint": "O caderno está na tenda, junto do lampião.", "won": "com o caderno dos cocais."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Morros", 0.651, 0.935, 0.0]]},
	"task": "Copiar o caderno das cargas",
	"brief": "De noite o palmeiral abafa a luz, mas a palha no chão entrega o passo. O caderno com as placas dos caminhões está na tenda. Copiem o caderno. A descida é de corda. Não há estrada.",
}
