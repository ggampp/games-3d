extends RefCounted

const FASE := {
	"id": "noite_cocais", "after": "pindare", "escape": true, "base": "babacu", "acampamento": "carvoaria", "mata": "cocais", "name": "Noite nos Cocais", "place": "Centro do Maranhão", "at": Vector2(-44.80, -6.20),
	"goal": "dados", "convoy": [], "clima": "noite", "when": "Noite de lua", "level": 2, "foes": 18, "seed": 5801,
	"lay": {"flip": -1.0, "start": 8.0, "river": -6.0, "camp": -2.0}, "mix": {"palmeira": 1.2},
	"say": {"dados": {"task": "Copie o caderno {casa}", "label": "Copiar o caderno", "done": "Caderno copiado! Sigam para a extração.", "hint": "O caderno está {casa}, junto do lampião.", "won": "com o caderno dos cocais."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Morros", 0.651, 0.935, 0.0]]},
	"task": "Copiar o caderno das cargas",
	"brief": "De noite o palmeiral abafa a luz, mas a palha no chão entrega o passo. O caderno com as placas dos caminhões está no barraco de tábua. Copiem o caderno. A descida é de corda. Não há estrada.",
}
