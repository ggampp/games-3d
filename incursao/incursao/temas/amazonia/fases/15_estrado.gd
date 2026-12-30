extends RefCounted

const FASE := {
	"id": "estrado", "after": "jurua", "escape": true, "base": "harpia", "acampamento": "estrados", "mata": "varzea", "flood": 0.30, "name": "O Estrado", "place": "Juruá em cheia, Amazonas", "at": Vector2(-70.05, -6.90),
	"goal": "dados", "convoy": [], "clima": "tempestade", "when": "Inverno, mata alagada", "level": 2, "foes": 18, "seed": 2441,
	"lay": {"flip": 1.0, "start": -8.0, "river": 5.0, "camp": 2.0}, "mix": {"palmeira": 1.9, "antigo": 1.5, "embauba": 1.2, "bambu": 0.7},
	"say": {"dados": {"task": "Copie o caderno da tenda", "hint": "O caderno está {casa}.", "label": "Copiar o caderno",
		"done": "Caderno copiado! Sigam para a extração.", "won": "com o caderno do estrado."}},
	"region": {"km": 16.0, "x": 0.4, "names": [["Rio Eiru", 0.829, 0.918, 3.0]]},
	"task": "Copiar o caderno do estrado",
	"brief": "No inverno este trecho do Juruá entra na mata. O acampamento é um estrado de paus sobre a água barrenta, e o caderno de quem tira madeira por aqui está no estrado dos fundos. Copiem o caderno. A descida é de corda, na restinga. Fora do rastro a água dá na canela: segura o passo e faz barulho.",
}
