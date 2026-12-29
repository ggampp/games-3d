extends RefCounted

const FASE := {
	"id": "bico", "after": "galeria_to", "escape": true, "base": "curio", "mata": "varzea", "flood": 0.28, "name": "Igarapé do Bico", "place": "Bico do Papagaio, Tocantins", "at": Vector2(-47.85, -5.45),
	"tents": ["toldo", "barraca_pau", "barraca_remendada", "toldo"],
	"gear": [["caixa_metal", -13.5, 13.0, 0.3], ["mesa_radio", 15.8, -4.4, 1.2], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", -14.0, 12.6, 0.8]],
	"goal": "dados", "convoy": [], "clima": "tempestade", "when": "Inverno, noite de temporal", "level": 2, "foes": 16, "seed": 5981,
	"lay": {"flip": 1.0, "start": 6.0, "river": 8.0, "camp": 3.0}, "mix": {"palmeira": 1.2},
	"say": {"dados": {"task": "Copie o caderno na tenda de comando", "label": "Copiar o caderno", "done": "Caderno copiado! Sigam para a extração.", "hint": "O caderno está na tenda, em cima do estrado.", "won": "com o caderno do Bico."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Augustinópolis", 0.125, 0.7, 0.0]]},
	"task": "Copiar o caderno do estrado",
	"brief": "Na tempestade o igarapé entra na mata, e o acampamento sobe para um estrado de paus. O caderno está na tenda. Copiem o caderno enquanto a chuva cobre o barulho. A descida é de corda, na restinga. Fora do rastro é água: segura o passo e faz barulho.",
}
