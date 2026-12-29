extends RefCounted

const FASE := {
	"id": "furo_ro", "after": "jamari", "escape": true, "base": "mutum", "mata": "varzea", "flood": 0.34, "name": "O Furo", "place": "Furo do Madeira, Rondônia", "at": Vector2(-64.65, -9.45),
	"tents": ["toldo", "barraca_pau", "barraca_remendada", "toldo"],
	"gear": [["caixa_metal", -13.5, 13.0, 0.3], ["mesa_radio", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "dados", "convoy": [], "clima": "tempestade", "when": "Inverno, noite de temporal", "level": 3, "foes": 21, "seed": 3259,
	"lay": {"flip": 1.0, "start": 10.0, "river": -7.0, "camp": -4.0}, "mix": {"palmeira": 1.2, "antigo": 1.3},
	"say": {"dados": {"task": "Copie o caderno na tenda de comando", "label": "Copiar o caderno", "done": "Caderno copiado! Sigam para a extração.", "hint": "O caderno está na tenda, em cima do estrado.", "won": "com o caderno do furo."}},
	"region": {"km": 16.0, "x": 0.4, "names": []},
	"task": "Copiar o caderno do estrado",
	"brief": "Na cheia este furo do Madeira entra na mata, e o acampamento fica em cima de um estrado de paus. O caderno está na tenda. Copiem o caderno. Com o temporal ninguém ouve nem enxerga direito. A descida é de corda, na restinga. Fora do rastro é água: segura o passo e faz barulho.",
}
