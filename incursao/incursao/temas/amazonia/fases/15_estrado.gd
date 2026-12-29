extends RefCounted

const FASE := {
	"id": "estrado", "after": "jurua", "escape": true, "base": "harpia", "mata": "varzea", "flood": 0.30, "name": "O Estrado", "place": "Juruá em cheia, Amazonas", "at": Vector2(-70.05, -6.90),
	"tents": ["toldo", "barraca_pau", "barraca_remendada", "toldo"],
	"gear": [["caixa_metal", -13.5, 13.0, 0.3], ["cama_rede", -17.6, -0.6, 1.5], ["corda_rolo", 15.8, -4.4, 1.2], ["toldo", -14.2, 12.4, 0.6]],
	"goal": "dados", "convoy": [], "clima": "tempestade", "when": "Inverno, mata alagada", "level": 2, "foes": 18, "seed": 2441,
	"lay": {"flip": 1.0, "start": -8.0, "river": 5.0, "camp": 2.0}, "mix": {"palmeira": 1.9, "antigo": 1.5, "embauba": 1.2, "bambu": 0.7},
	"say": {"dados": {"task": "Copie o caderno da tenda", "hint": "O caderno está na tenda do estrado.", "label": "Copiar o caderno",
		"done": "Caderno copiado! Sigam para a extração.", "won": "com o caderno do estrado."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Eiru", 0.829, 0.918, 3.0]]},
	"task": "Copiar o caderno do estrado",
	"brief": "No inverno este trecho do Juruá entra na mata. O acampamento é um estrado de paus sobre a água barrenta, e o caderno de quem tira madeira por aqui está na tenda. Copiem o caderno. A descida é de corda, na restinga. Fora do rastro a água dá na canela: segura o passo e faz barulho.",
}
